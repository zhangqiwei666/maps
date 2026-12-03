import { NativeEmbedBuilderOptions, NativeEmbedEvent, UTSJSONObject, defineNativeEmbed } from '@dcloudio/uni-app-runtime'
import {
  AMap, CameraUpdateFactory, LatLng, MapView, MapViewComponent, MapViewManager,
  Marker, MarkerOptions, Polyline, PolylineOptions, Circle, CircleOptions,
  Polygon, PolygonOptions, MapType, MultiPointOverlay, MultiPointOverlayOptions,
  MultiPointItem, HeatMapBuilder, WeightedLatLng, Gradient, CustomMapStyleOptions,
  OnMarkerDragListener, OnCameraChangeListener, CameraPosition, TileOverlay, OnMapScreenShotListener,
  LatLngBounds, TileProvider, Tile, TileOverlayOptions, BitmapDescriptor, Point,
  BitmapDescriptorFactory, MyLocationStyle, MovingPointOverlay, SpatialRelationUtil
} from '@amap/amap_lbs_map3d'
import { NodeRenderType } from '@kit.ArkUI'
import { ArrayList, util } from '@kit.ArkTS'
import geoLocationManager from '@ohos.geoLocationManager'
import { http } from '@kit.NetworkKit'
import image from '@ohos.multimedia.image'
import fs from '@ohos.file.fs'
import common from '@ohos.app.ability.common'

export interface AmapEmbedOptions extends NativeEmbedBuilderOptions {
  center?: string
  zoomLevel?: number
  mapViewName?: string
  command?: string
  commandId?: number
  payload?: string
  useTianditu?: boolean
  useTiandituZhuji?: boolean
  useTiandituYingxiang?: boolean
  keyTianditu?: string
}

let viewCounter = 0
let activeMap: AMap | null = null
let activeMapView: MapView | null = null
let activeMapOptions: AmapEmbedOptions | null = null
const markers = new Map<string, Marker>()
const markerInfo = new Map<string, MarkerPayload>()
const polylines = new Map<string, Polyline>()
const circles = new Map<string, Circle>()
const polygons = new Map<string, Polygon>()
const heatMaps = new Map<string, TileOverlay>()
const massPoints = new Map<string, MultiPointOverlay>()
const massPointData = new Map<string, Array<UTSJSONObject>>()
const moveTimers = new Map<string, number>()
const moveRemoveTimers = new Map<string, number>()
const moveOverlays = new Map<string, MovingPointOverlay>()
const tiles = new Map<string, TileOverlay>()
let locationTimer: number = 0
let mapContext: common.UIAbilityContext | null = null
let tiandituSignature = ''
let pendingMapTypePayload: string | null = null
let cameraChangeCount = 0
let lastCameraWillEmitAt = 0
const cameraEventIntervalMs = 50
// 捏合缩放诊断状态（只打日志，不改缩放）
let diagTouchCount = 0
let diagCameraDuringPinch = 0
let diagLastZoom = -1
let diagLastZoomAt = 0
let diagPinchStartedAt = 0
let diagStallLogged = false
let diagGestureListenerEnabled = false
let diagPinchTimer: number = 0
// Keep logging enabled by default for compatibility with Android and iOS.
// Calls to setPluginLogEnabled(false) disable all regular Harmony debug logs.
let pluginLogEnabled = true

export function setHarmonyPluginLogEnabled(enabled: boolean): void {
  pluginLogEnabled = enabled
}

export function debugLog(message: string): void {
  if (pluginLogEnabled) console.log(message)
}

interface MapTypePayload {
  mapType?: string | number
}

interface TogglePayload {
  show?: boolean
  enable?: boolean
}

interface CameraPayload {
  lat?: number
  lng?: number
  zoomLevel?: number
  degree?: number
  min?: number
  max?: number
  switchToLanguage?: string
}

interface MarkerPayload {
  id?: string
  lat?: number
  lng?: number
  lon?: number
  title?: string
  subtitle?: string
  draggable?: boolean
  zIndex?: number
  visible?: boolean
  anchor?: string
  rotate?: number
  rotation?: number
  icon?: string
  iconBase64?: string
  texture?: string
  iconWidth?: number
  iconHeight?: number
  iconRadius?: number
  duration?: number
  removeMarkerWhenFinish?: boolean
}

interface MarkerFitPayload {
  markers?: Array<MarkerPayload>
  paddingLeft?: number
  paddingRight?: number
  paddingTop?: number
  paddingBottom?: number
  animated?: boolean
}

interface MarkerPointPayload {
  lat?: number
  lng?: number
  lon?: number
}

interface MarkerAnimationPayload extends MarkerPayload {
  points?: Array<string | MarkerPointPayload>
  /** 是否沿路径自动旋转，缺省 true（与 Android/iOS 对齐）；false 时图标朝向固定 */
  autoRotate?: boolean
}

interface CoordinateOverlayPayload {
  id?: string
  points?: string[]
  lat?: number
  lng?: number
  lon?: number
  radius?: number
  width?: number
  isDottedLine?: boolean
  color?: string
  lineWidth?: number
  strokeColor?: string
  fillColor?: string
  zIndex?: number
  visible?: boolean
  texture?: string
}

interface MyLocationIconPayload {
  icon?: string
  iconBase64?: string
  iconWidth?: number
  iconHeight?: number
  show?: boolean
  locationType?: number
  anchorX?: number
  anchorY?: number
}

interface CameraChangePayload {
  lat: number
  lng: number
  centerLat: number
  centerLon: number
  zoom: number
  rotation: number
  leftTopLat?: number
  leftTopLng?: number
  rightBottomLat?: number
  rightBottomLng?: number
}

interface ProjectionPointPayload {
  lat?: number
  lng?: number
  lon?: number
  x?: number
  y?: number
}

interface HeatMapPointPayload {
  lat?: number
  lng?: number
  intensity?: number
}

interface HeatMapGradientPayload {
  colors?: Array<string>
  startPoints?: Array<number>
}

interface HeatMapPayload {
  id?: string
  points?: Array<HeatMapPointPayload>
  gradient?: HeatMapGradientPayload
  opacity?: number
  radius?: number
  zIndex?: number
  visible?: boolean
}

function cameraPayload(value: string): CameraPayload | null {
  try { return JSON.parse(value) as CameraPayload } catch (e) { console.error(`[pow-amapall][harmony] invalid camera payload: ${value}, error=${e}`); return null }
}

function toggleValue(value: string, preferEnable: boolean = false): boolean {
  try {
    const payload = JSON.parse(value) as TogglePayload
    if (preferEnable && payload.enable != null) return payload.enable
    if (payload.show != null) return payload.show
    return payload.enable ?? false
  } catch (e) {
    console.error(`[pow-amapall][harmony] invalid toggle payload: ${value}, error=${e}`)
    return false
  }
}

class AmapUrlTileProvider extends TileProvider {
  private template: string
  constructor(template: string) { super(); this.template = template }
  getTileWidth(): number { return 256 }
  getTileHeight(): number { return 256 }
  async getTile(x: number, y: number, zoom: number): Promise<Tile | undefined> {
    try {
      const server = ((x + y + zoom) % 8 + 8) % 8
      const url = this.template.replace('{x}', String(x)).replace('{y}', String(y)).replace('{z}', String(zoom)).replace('{s}', String(server))
      const request = http.createHttp(); const response = await request.request(url, { method: http.RequestMethod.GET, expectDataType: http.HttpDataType.ARRAY_BUFFER }); request.destroy()
      if (response.responseCode != 200 || response.result == null) return undefined
      return Tile.obtain(256, 256, new Uint8Array(response.result as ArrayBuffer))
    } catch (_e) { return undefined }
  }
}


function resetPinchDiag(): void {
  if (diagPinchTimer != 0) {
    clearInterval(diagPinchTimer)
    diagPinchTimer = 0
  }
  diagTouchCount = 0
  diagCameraDuringPinch = 0
  diagLastZoom = -1
  diagLastZoomAt = 0
  diagPinchStartedAt = 0
  diagStallLogged = false
}

function logPinchDiag(tag: string, map: AMap, extra: string = ''): void {
  const camera = map.getCameraPosition()
  const ui = map.getUiSettings()
  debugLog(`[pow-amapall][harmony][pinch-diag] ${tag} touches=${diagTouchCount}, zoom=${camera?.zoom ?? 'na'}, tilt=${camera?.tilt ?? 'na'}, bearing=${camera?.bearing ?? 'na'}, zoomGestures=${ui?.isZoomGesturesEnabled() ?? 'na'}, scroll=${ui?.isScrollGesturesEnabled() ?? 'na'}, rotate=${ui?.isRotateGesturesEnabled() ?? 'na'}, tiltGestures=${ui?.isTiltGesturesEnabled() ?? 'na'}, cameraDuringPinch=${diagCameraDuringPinch}, gestureListener=${diagGestureListenerEnabled}${extra.length > 0 ? ', ' + extra : ''}`)
}

function startPinchDiagTimer(map: AMap): void {
  if (diagPinchTimer != 0) {
    clearInterval(diagPinchTimer)
    diagPinchTimer = 0
  }
  diagPinchTimer = setInterval(() => {
    if (diagTouchCount < 2) {
      if (diagPinchTimer != 0) {
        clearInterval(diagPinchTimer)
        diagPinchTimer = 0
      }
      return
    }
    const zoomNow = map.getCameraPosition()?.zoom ?? -1
    const now = Date.now()
    if (diagLastZoom >= 0 && Math.abs(zoomNow - diagLastZoom) >= 0.0001) {
      diagLastZoom = zoomNow
      diagLastZoomAt = now
      diagStallLogged = false
      return
    }
    if (!diagStallLogged && diagLastZoomAt > 0 && now - diagLastZoomAt > 150) {
      diagStallLogged = true
      logPinchDiag('STALL_SUSPECT', map, `source=timer, lastZoomChangeAgeMs=${now - diagLastZoomAt}, cameraEvents=${diagCameraDuringPinch}`)
    }
  }, 100)
}

function noteCameraDuringPinch(map: AMap, zoom: number): void {
  if (diagTouchCount < 2) return
  diagCameraDuringPinch += 1
  const now = Date.now()
  if (diagLastZoom >= 0 && Math.abs(zoom - diagLastZoom) < 0.0001) {
    // zoom 未变
  } else {
    diagLastZoom = zoom
    diagLastZoomAt = now
    diagStallLogged = false
  }
}

function normalizedEventName(value: string): string {
  let normalized = value.trim().toLowerCase()
  if (normalized.startsWith('on:')) normalized = normalized.substring(3)
  else if (normalized.startsWith('on')) normalized = normalized.substring(2)
  return normalized.split('-').join('').split('_').join('')
}

function emit(options: AmapEmbedOptions, name: string, detail?: ESObject): void {
  let callback = options.on?.get(name)
  if (callback == null && options.on != null) {
    const expected = normalizedEventName(name)
    options.on.forEach((candidate, key) => {
      if (callback == null && normalizedEventName(key) == expected) callback = candidate
    })
  }
  if (callback == null) {
    debugLog(`[pow-amapall][harmony] event skipped: ${name}, no page callback`)
    return
  }
  try {
    callback({ detail: detail } as NativeEmbedEvent)
  } catch (e) {
    console.error(`[pow-amapall][harmony] event callback failed: ${name}, error=${e}`)
  }
}

function jsonObject(value: string | undefined): UTSJSONObject | null {
  if (value == null || value.length == 0) return null
  try { return JSON.parse(value) as UTSJSONObject } catch (e) { console.error(`[pow-amapall][harmony] invalid command payload: ${value}, error=${e}`); return null }
}

function coordinateOverlayPayload(value: string): CoordinateOverlayPayload | null {
  if (value.length == 0) return null
  try { return JSON.parse(value) as CoordinateOverlayPayload }
  catch (e) { debugLog(`[pow-amapall][harmony] invalid overlay payload: ${value}, error=${e}`); return null }
}

async function setMyLocationIcon(value: string): Promise<void> {
  let stage = 'parse-payload'
  try {
    const map = activeMap
    if (map == null) { debugLog('[pow-amapall][harmony] setMyLocationIcon skipped: map is not ready'); return }
    const payload = value.length == 0 ? {} as MyLocationIconPayload : JSON.parse(value) as MyLocationIconPayload
    const style = new MyLocationStyle()
    if (payload.show != null) style.showMyLocation(payload.show)
    if (payload.locationType != null) style.myLocationType(payload.locationType)
    if (payload.anchorX != null && payload.anchorY != null) style.anchor(payload.anchorX, payload.anchorY)
    const rawIcon = payload.iconBase64 ?? payload.icon ?? null
    if (rawIcon == null) {
      stage = 'apply-default-style'
      map.setMyLocationStyle(style)
      map.setMyLocationEnabled(true)
      debugLog('[pow-amapall][harmony] setMyLocationIcon applied default icon')
      return
    }
    stage = 'load-icon'
    debugLog(`[pow-amapall][harmony] setMyLocationIcon loading icon: base64=${payload.iconBase64 != null}, width=${payload.iconWidth ?? 0}, height=${payload.iconHeight ?? 0}`)
    const pixelMap = await loadPixelMapFromRaw(rawIcon, payload.iconWidth, payload.iconHeight)
    if (activeMap !== map) { debugLog('[pow-amapall][harmony] setMyLocationIcon skipped: map changed while loading icon'); return }
    if (pixelMap == null) {
      debugLog('[pow-amapall][harmony] setMyLocationIcon failed: icon could not be decoded or downloaded')
      return
    }
    stage = 'create-icon-descriptor'
    const icon = await BitmapDescriptorFactory.fromPixelMap(pixelMap)
    if (icon == null || activeMap !== map) { debugLog('[pow-amapall][harmony] setMyLocationIcon failed: icon descriptor is empty or map changed'); return }
    stage = 'apply-custom-style'
    style.myLocationIcon(icon)
    map.setMyLocationStyle(style)
    map.setMyLocationEnabled(true)
    debugLog('[pow-amapall][harmony] setMyLocationIcon applied custom icon')
  } catch (e) { debugLog(`[pow-amapall][harmony] setMyLocationIcon failed: stage=${stage}, error=${e}`) }
}

function applyMapType(value: string, source: string): boolean {
  const map = activeMap
  if (map == null) { console.error(`[pow-amapall][harmony] setMapType ignored: map is not ready, source=${source}, payload=${value}`); return false }
  let object: MapTypePayload | null = null
  try { object = JSON.parse(value) as MapTypePayload } catch (e) { console.error(`[pow-amapall][harmony] setMapType ignored: payload is invalid, source=${source}, error=${e}`); return false }
  if (object == null) { console.error(`[pow-amapall][harmony] setMapType ignored: payload is empty or invalid, source=${source}`); return false }
  const rawValue = object.mapType
  let type = ''
  if (typeof rawValue == 'number') type = String(rawValue)
  else if (typeof rawValue == 'string') type = rawValue.toLowerCase()
  let mapType = MapType.MAP_TYPE_NORMAL
  if (type == '2' || type == 'satellite') mapType = MapType.MAP_TYPE_SATELLITE
  else if (type == '3' || type == 'night') mapType = MapType.MAP_TYPE_NIGHT
  else if (type == '4' || type == 'navi' || type == 'navigation') mapType = MapType.MAP_TYPE_NAVI
  else if (type == '5' || type == 'bus' || type == 'transit') mapType = MapType.MAP_TYPE_BUS
  else if (type == '6' || type == 'navinight' || type == 'navigationnight') mapType = MapType.MAP_TYPE_NAVI_NIGHT
  try {
    debugLog(`[pow-amapall][harmony] setMapType source=${source}, requested=${type || 'normal'}`)
    map.setMapType(mapType)
    debugLog(`[pow-amapall][harmony] setMapType applied=${type || 'normal'}`)
    return true
  } catch (e) { console.error(`[pow-amapall][harmony] setMapType failed: requested=${type}, error=${e}`); return false }
}

export function setHarmonyMapType(value: string): boolean {
  const applied = applyMapType(value, 'direct')
  if (!applied && activeMap == null) pendingMapTypePayload = value
  return applied
}

export function dispatchHarmonyMapCommand(command: string, payload: string): boolean {
  const options = activeMapOptions
  if (options == null) {
    console.error(`[pow-amapall][harmony] command ignored: map options are not ready, command=${command}`)
    return false
  }
  debugLog(`[pow-amapall][harmony] direct command=${command}, payload=${payload}`)
  const commandOptions: AmapEmbedOptions = {
    x: options.x,
    y: options.y,
    width: options.width,
    height: options.height,
    visibility: options.visibility,
    on: options.on,
    center: options.center,
    zoomLevel: options.zoomLevel,
    mapViewName: options.mapViewName,
    command: command,
    commandId: (options.commandId ?? 0) + 1,
    payload: payload,
    useTianditu: options.useTianditu,
    useTiandituZhuji: options.useTiandituZhuji,
    useTiandituYingxiang: options.useTiandituYingxiang,
    keyTianditu: options.keyTianditu
  }
  try { handleCommand(commandOptions); return true }
  catch (e) { console.error(`[pow-amapall][harmony] direct command failed: command=${command}, error=${e}`); return false }
}

function center(value: string | undefined): LatLng | null {
  if (value == null) return null
  const p = value.split(',')
  if (p.length < 2) return null
  const lng = parseFloat(p[0]); const lat = parseFloat(p[1])
  return isNaN(lat) || isNaN(lng) ? null : new LatLng(lat, lng)
}

function color(value: string | null, fallback: number): number {
  if (value == null || value.length == 0) return fallback
  let s = value.replace('#', '')
  if (s.length == 6) s = 'FF' + s
  const n = parseInt(s, 16)
  return isNaN(n) ? fallback : n
}

function pointList(value: UTSJSONObject | null, key: string = 'points'): Array<LatLng> {
  const result: Array<LatLng> = []
  const points = value?.getArray<string>(key)
  if (points == null) return result
  for (let i = 0; i < points.length; i++) {
    const p = points[i].split(',')
    if (p.length >= 2) {
      const lng = parseFloat(p[0]); const lat = parseFloat(p[1])
      if (!isNaN(lat) && !isNaN(lng)) result.push(new LatLng(lat, lng))
    }
  }
  return result
}

function objectPointList(value: UTSJSONObject | null, key: string = 'points'): Array<LatLng> {
  const result: Array<LatLng> = []
  const points = value?.getArray<UTSJSONObject>(key)
  if (points == null) return result
  for (let i = 0; i < points.length; i++) {
    const lat = points[i].getNumber('lat')
    const lng = points[i].getNumber('lng') ?? points[i].getNumber('lon')
    if (lat != null && lng != null) result.push(new LatLng(lat, lng))
  }
  return result
}

function clearOverlay<T>(items: Map<string, T>, remove: (item: T) => void): void {
  items.forEach((item) => remove(item)); items.clear()
}

function syncTianditu(options: AmapEmbedOptions): void {
  if (activeMap == null) return
  const imageEnabled = options.useTianditu == true || options.useTiandituYingxiang == true
  const labelEnabled = options.useTianditu == true || options.useTiandituZhuji == true
  const key = options.keyTianditu ?? ''; const signature = `${imageEnabled}:${labelEnabled}:${key}`
  if (signature == tiandituSignature) return
  tiandituSignature = signature
  const imageId = '__pow_tianditu_image'; const labelId = '__pow_tianditu_label'
  tiles.get(imageId)?.remove(); tiles.delete(imageId); tiles.get(labelId)?.remove(); tiles.delete(labelId)
  if (key.length == 0) return
  if (imageEnabled) { const url = `https://t{s}.tianditu.gov.cn/DataServer?T=img_w&x={x}&y={y}&l={z}&tk=${key}`; const overlay = activeMap.addTileOverlay(new TileOverlayOptions().tileProvider(new AmapUrlTileProvider(url)).zIndex(-30)); if (overlay != null) tiles.set(imageId, overlay) }
  if (labelEnabled) { const url = `https://t{s}.tianditu.gov.cn/DataServer?T=cia_w&x={x}&y={y}&l={z}&tk=${key}`; const overlay = activeMap.addTileOverlay(new TileOverlayOptions().tileProvider(new AmapUrlTileProvider(url)).zIndex(-20)); if (overlay != null) tiles.set(labelId, overlay) }
}

async function loadPixelMap(item: UTSJSONObject): Promise<image.PixelMap | null> {
  return loadPixelMapFromRaw(item.getString('iconBase64') ?? item.getString('icon') ?? item.getString('texture'))
}

function applyRoundedCorners(pixelMap: image.PixelMap, radius: number): void {
  const info = pixelMap.getImageInfoSync()
  const width = info.size.width
  const height = info.size.height
  const maxRadius = Math.min(width, height) / 2
  const safeRadius = Math.max(0, Math.min(radius, maxRadius))
  if (safeRadius <= 0) return
  const buffer = new ArrayBuffer(pixelMap.getPixelBytesNumber())
  pixelMap.readPixelsToBufferSync(buffer)
  const bytes = new Uint8Array(buffer)
  const stride = pixelMap.getBytesNumberPerRow()
  for (let y = 0; y < height; y++) {
    for (let x = 0; x < width; x++) {
      let dx = 0
      let dy = 0
      if (x < safeRadius) dx = safeRadius - x - 0.5
      else if (x >= width - safeRadius) dx = x - (width - safeRadius - 0.5)
      if (y < safeRadius) dy = safeRadius - y - 0.5
      else if (y >= height - safeRadius) dy = y - (height - safeRadius - 0.5)
      if (dx > 0 && dy > 0 && dx * dx + dy * dy > safeRadius * safeRadius) bytes[y * stride + x * 4 + 3] = 0
    }
  }
  pixelMap.writePixelsSync({ pixels: buffer, offset: 0, stride: stride, region: { x: 0, y: 0, size: { width: width, height: height } } })
}

async function loadPixelMapFromRaw(raw: string | null, width?: number, height?: number, radius?: number): Promise<image.PixelMap | null> {
  try {
    if (raw == null || raw.length == 0) return null
    let bytes: ArrayBuffer | null = null
    if (raw.startsWith('data:image')) {
      const helper = new util.Base64Helper(); bytes = helper.decodeSync(raw.substring(raw.indexOf(',') + 1)).buffer as ArrayBuffer
    } else if (raw.startsWith('http')) {
      const request = http.createHttp(); const response = await request.request(raw, { method: http.RequestMethod.GET, expectDataType: http.HttpDataType.ARRAY_BUFFER }); request.destroy()
      if (response.responseCode == 200 && response.result != null) bytes = response.result as ArrayBuffer
    } else if (fs.accessSync(raw)) {
      const file = fs.openSync(raw, fs.OpenMode.READ_ONLY); const stat = fs.statSync(raw); bytes = new ArrayBuffer(stat.size); fs.readSync(file.fd, bytes); fs.closeSync(file)
    }
    if (bytes == null) return null
    const source = image.createImageSource(bytes)
    const decodeOptions: image.DecodingOptions = { desiredPixelFormat: image.PixelMapFormat.RGBA_8888, editable: true }
    if (width != null && height != null && width > 0 && height > 0) decodeOptions.desiredSize = { width: Math.round(width), height: Math.round(height) }
    const pixelMap = source.createPixelMapSync(decodeOptions)
    source.release()
    if (pixelMap != null && radius != null && radius > 0) applyRoundedCorners(pixelMap, radius)
    return pixelMap
  } catch (_e) { return null }
}

function applyMarkerIcon(marker: Marker, item: MarkerPayload): void {
  const raw = item.iconBase64 ?? item.icon ?? item.texture
  if (raw == null || raw.length == 0) return
  debugLog(`[pow-amapall][harmony] marker icon id=${item.id ?? ''}, width=${item.iconWidth ?? 0}, height=${item.iconHeight ?? 0}, radius=${item.iconRadius ?? 0}`)
  loadPixelMapFromRaw(raw, item.iconWidth, item.iconHeight, item.iconRadius).then(async (pixelMap) => { if (pixelMap != null) { const icon = await BitmapDescriptorFactory.fromPixelMap(pixelMap); if (icon != null) marker.setIcon(icon) } }).catch(() => {})
}

function addMarkers(value: string): void {
  if (activeMap == null) return
  let list: Array<MarkerPayload> = []
  try { list = JSON.parse(value) as Array<MarkerPayload> } catch (e) { console.error(`[pow-amapall][harmony] addMarkers invalid payload: ${value}, error=${e}`); return }
  if (list == null) return
  debugLog(`[pow-amapall][harmony] addMarkers count=${list.length}`)
  for (let i = 0; i < list.length; i++) {
    const item = list[i]
    const id = item.id; const lat = item.lat; const lng = item.lng ?? item.lon
    debugLog(`[pow-amapall][harmony] addMarker index=${i}, id=${id ?? ''}, lat=${lat ?? ''}, lng=${lng ?? ''}`)
    if (id == null || lat == null || lng == null) { console.error(`[pow-amapall][harmony] addMarker skipped index=${i}, missing id/lat/lng`); continue }
    const previous = markers.get(id)
    if (previous != null) { previous.remove(); markerInfo.delete(previous.getId()) }
    const opts = new MarkerOptions(); opts.setPosition(new LatLng(lat, lng))
    if (item.title != null) opts.setTitle(item.title)
    if (item.subtitle != null) opts.setSnippet(item.subtitle)
    if (item.draggable != null) opts.setDraggable(item.draggable)
    if (item.zIndex != null) opts.setZIndex(item.zIndex)
    if (item.visible != null) opts.setVisible(item.visible)
    opts.setAnchor(item.anchor == 'bottomCenter' ? 0.5 : 0.5, item.anchor == 'bottomCenter' ? 1 : 0.5)
    const marker = activeMap.addMarker(opts)
    if (marker != null) { markers.set(id, marker); markerInfo.set(marker.getId(), item); applyMarkerIcon(marker, item) }
  }
}

function removeMarkers(value: string): void {
  let list: Array<MarkerPayload> = []
  try { list = JSON.parse(value) as Array<MarkerPayload> } catch (e) { console.error(`[pow-amapall][harmony] removeMarkers invalid payload: ${value}, error=${e}`); return }
  for (let i = 0; i < list.length; i++) {
    const id = list[i].id; if (id == null) continue
    stopMoveAnimation(id, true)
  }
}

/** 停止并清理指定 id 的平滑移动（含原生 MovingPointOverlay / 固定朝向插值） */
function stopMoveAnimation(id: string, removeMarker: boolean): void {
  const oldTimer = moveTimers.get(id)
  if (oldTimer != null) {
    clearInterval(oldTimer)
    moveTimers.delete(id)
  }
  const removeTimer = moveRemoveTimers.get(id)
  if (removeTimer != null) {
    clearTimeout(removeTimer)
    moveRemoveTimers.delete(id)
  }
  const smooth = moveOverlays.get(id)
  if (smooth != null) {
    try {
      smooth.stopMove()
      if (removeMarker) {
        // destroy 会停止滑动并销毁内部 Marker
        smooth.destroy()
      }
    } catch (e) {
      console.error(`[pow-amapall][harmony] stopMoveAnimation smooth failed id=${id}, error=${e}`)
    }
    moveOverlays.delete(id)
  }
  if (removeMarker) {
    const marker = markers.get(id)
    if (marker != null) {
      try { marker.remove() } catch (_e) {}
      markerInfo.delete(marker.getId())
      markers.delete(id)
    }
  }
}

function stopAllMoveAnimations(): void {
  const ids: string[] = []
  moveTimers.forEach((_timer, id) => { ids.push(id) })
  moveOverlays.forEach((_smooth, id) => { if (ids.indexOf(id) < 0) ids.push(id) })
  moveRemoveTimers.forEach((_timer, id) => { if (ids.indexOf(id) < 0) ids.push(id) })
  for (let i = 0; i < ids.length; i++) {
    stopMoveAnimation(ids[i], true)
  }
}

function updateMarker(value: string): void {
  let list: Array<MarkerPayload> = []
  try { list = value.trim().startsWith('[') ? JSON.parse(value) as Array<MarkerPayload> : [JSON.parse(value) as MarkerPayload] } catch (e) { console.error(`[pow-amapall][harmony] updateMarker invalid payload: ${value}, error=${e}`); return }
  for (let i = 0; i < list.length; i++) {
    const obj = list[i]; const id = obj.id; if (id == null) continue
    const marker = markers.get(id); if (marker == null) continue
    const lat = obj.lat; const lng = obj.lng ?? obj.lon
    if (lat != null && lng != null) marker.setPosition(new LatLng(lat, lng))
    if (obj.title != null) marker.setTitle(obj.title)
    if (obj.subtitle != null) marker.setSnippet(obj.subtitle)
    const rotate = obj.rotate ?? obj.rotation; if (rotate != null) marker.setRotateAngle(rotate)
    markerInfo.set(marker.getId(), obj)
    applyMarkerIcon(marker, obj)
  }
}

function parseMoveAnimationPoints(animation: MarkerAnimationPayload): LatLng[] {
  const points: LatLng[] = []
  const rawPoints = animation.points
  if (rawPoints == null) return points
  for (let i = 0; i < rawPoints.length; i++) {
    const rawPoint = rawPoints[i]
    if (typeof rawPoint == 'string') {
      const parsed = center(rawPoint)
      if (parsed != null) points.push(parsed)
    } else {
      const lat = rawPoint.lat
      const lng = rawPoint.lng ?? rawPoint.lon
      if (lat != null && lng != null) points.push(new LatLng(lat, lng))
    }
  }
  return points
}

function toLatLngArrayList(points: LatLng[], startIndex: number = 0): ArrayList<LatLng> {
  const list = new ArrayList<LatLng>()
  for (let i = startIndex; i < points.length; i++) {
    list.add(points[i])
  }
  return list
}

/** 固定朝向平滑移动：只更新坐标，不按路径改朝向（与 Android autoRotate=false 对齐） */
function startFixedOrientationMove(
  id: string,
  marker: Marker,
  points: LatLng[],
  durationSec: number,
  removeMarkerWhenFinish: boolean,
  fixedRotate: number
): void {
  marker.setRotateAngle(fixedRotate)
  if (points.length <= 1) {
    marker.setPosition(points[0])
    if (removeMarkerWhenFinish) {
      stopMoveAnimation(id, true)
    }
    return
  }
  const durationMs = Math.max(50, durationSec * 1000)
  const started = Date.now()
  marker.setPosition(points[0])
  const timer = setInterval(() => {
    const current = markers.get(id)
    if (current == null) {
      clearInterval(timer)
      moveTimers.delete(id)
      return
    }
    const progress = Math.min(1, (Date.now() - started) / durationMs)
    const segmentCount = points.length - 1
    const scaled = progress * segmentCount
    const index = Math.min(segmentCount - 1, Math.floor(scaled))
    const t = scaled - index
    const from = points[index]
    const to = points[index + 1]
    current.setPosition(new LatLng(
      from.latitude + (to.latitude - from.latitude) * t,
      from.longitude + (to.longitude - from.longitude) * t
    ))
    // 固定朝向：不随路径改 rotateAngle
    current.setRotateAngle(fixedRotate)
    if (progress >= 1) {
      clearInterval(timer)
      moveTimers.delete(id)
      if (removeMarkerWhenFinish) {
        stopMoveAnimation(id, true)
      }
    }
  }, 16) as number
  moveTimers.set(id, timer)
}

/** 原生 MovingPointOverlay 平滑移动（与 Android autoRotate=true 对齐） */
function startNativeSmoothMove(
  id: string,
  marker: Marker,
  points: LatLng[],
  durationSec: number,
  removeMarkerWhenFinish: boolean
): void {
  if (activeMap == null) return
  if (points.length <= 1) {
    marker.setPosition(points[0])
    if (removeMarkerWhenFinish) {
      stopMoveAnimation(id, true)
    }
    return
  }

  const movePoints = points.slice()
  let startIndex = 0
  try {
    const pair = SpatialRelationUtil.calShortestDistanceLatLng(toLatLngArrayList(movePoints), movePoints[0])
    if (pair != null && pair[0] != null && pair[0] >= 0 && pair[0] < movePoints.length) {
      startIndex = pair[0]
      movePoints[startIndex] = movePoints[0]
    }
  } catch (e) {
    console.error(`[pow-amapall][harmony] SpatialRelationUtil failed: ${e}`)
  }

  const smooth = new MovingPointOverlay(activeMap, marker)
  moveOverlays.set(id, smooth)
  const duration = Math.max(1, Math.floor(durationSec))
  try {
    smooth.setPoints(toLatLngArrayList(movePoints, startIndex))
    smooth.setTotalDuration(duration)
    smooth.startSmoothMove()
    debugLog(`[pow-amapall][harmony] MovingPointOverlay started id=${id}, points=${movePoints.length - startIndex}, duration=${duration}s`)
  } catch (e) {
    console.error(`[pow-amapall][harmony] MovingPointOverlay start failed id=${id}, error=${e}`)
    moveOverlays.delete(id)
    return
  }

  if (removeMarkerWhenFinish) {
    const removeTimer = setTimeout(() => {
      moveRemoveTimers.delete(id)
      stopMoveAnimation(id, true)
    }, duration * 1000) as number
    moveRemoveTimers.set(id, removeTimer)
  }
}

function moveAnimation(value: string): void {
  let obj: MarkerAnimationPayload | null = null
  try { obj = JSON.parse(value) as MarkerAnimationPayload } catch (e) { console.error(`[pow-amapall][harmony] addMoveAnimation invalid payload: ${value}, error=${e}`); return }
  const id = obj?.id; if (obj == null || id == null) return
  const animation: MarkerAnimationPayload = obj
  // 缺省 true：与 Android/iOS 对齐，沿路径自动旋转；false 时图标朝向固定
  const autoRotate = animation.autoRotate != false
  const points = parseMoveAnimationPoints(animation)
  if (points.length == 0 || activeMap == null) return

  // 与 Android 一致：同 id 重新开始前先清掉旧动画与 marker
  stopMoveAnimation(id, true)

  const opts = new MarkerOptions()
  opts.setPosition(points[0])
  if (animation.title != null) opts.setTitle(animation.title)
  const anchor = animation.anchor
  opts.setAnchor(0.5, anchor == 'bottomCenter' ? 1 : 0.5)
  opts.setZIndex(9000)
  const marker = activeMap.addMarker(opts)
  if (marker == null) return
  markers.set(id, marker)
  markerInfo.set(marker.getId(), animation)
  applyMarkerIcon(marker, animation)

  const durationSec = Math.max(0.05, animation.duration ?? 1)
  const removeWhenFinish = animation.removeMarkerWhenFinish == true
  const fixedRotate = animation.rotate ?? animation.rotation ?? 0

  if (autoRotate) {
    startNativeSmoothMove(id, marker, points, durationSec, removeWhenFinish)
  } else {
    startFixedOrientationMove(id, marker, points, durationSec, removeWhenFinish, fixedRotate)
  }
}

function screenshot(options: AmapEmbedOptions): void {
  if (activeMap == null) return
  activeMap.getMapScreenShot({ onMapScreenShot: (bitmap, status) => {
    if (bitmap == null || mapContext == null) { emit(options, 'mapScreenshotRes', { status: status }); return }
    try {
      const packer = image.createImagePacker()
      packer.packing(bitmap, { format: 'image/png', quality: 100 }).then((data) => {
        const path = `${mapContext!.cacheDir}/pow-amapall-${Date.now()}.png`; const file = fs.openSync(path, fs.OpenMode.CREATE | fs.OpenMode.WRITE_ONLY); fs.writeSync(file.fd, data); fs.closeSync(file); packer.release(); emit(options, 'mapScreenshotRes', { path: path, hasGrid: status == 0, timestamp: Date.now() })
      }).catch(() => { packer.release(); emit(options, 'mapScreenshotRes', { status: status }) })
    } catch (_e) { emit(options, 'mapScreenshotRes', { status: status }) }
  } })
}

function projection(value: string, toScreen: boolean, options: AmapEmbedOptions): void {
  if (activeMap == null) return
  let points: Array<ProjectionPointPayload> = []
  try { points = JSON.parse(value) as Array<ProjectionPointPayload> }
  catch (e) { debugLog(`[pow-amapall][harmony] projection invalid payload, toScreen=${toScreen}, error=${e}`); return }
  const projection = activeMap.getProjection()
  if (projection == null) { debugLog('[pow-amapall][harmony] projection skipped: map projection is unavailable'); return }
  let converted = 0
  try {
    for (let i = 0; i < points.length; i++) {
      const point = points[i]
      if (toScreen) {
        const lat = point.lat
        const lng = point.lng ?? point.lon
        if (lat == null || lng == null) { debugLog(`[pow-amapall][harmony] projection skipped item=${i}: missing lat/lng`); continue }
        const screen = projection.toScreenLocationSync(new LatLng(lat, lng))
        if (screen != null) { point.x = screen.x; point.y = screen.y; converted++ }
      } else {
        const x = point.x
        const y = point.y
        if (x == null || y == null) { debugLog(`[pow-amapall][harmony] projection skipped item=${i}: missing x/y`); continue }
        const coordinate = projection.fromScreenLocationSync(new Point(x, y))
        if (coordinate != null) { point.lat = coordinate.latitude; point.lng = coordinate.longitude; converted++ }
      }
    }
    const eventName = toScreen ? 'screenPointByLngLatRes' : 'latLngByscreenPointRes'
    debugLog(`[pow-amapall][harmony] projection completed: event=${eventName}, input=${points.length}, converted=${converted}`)
    debugLog(`[pow-amapall][harmony] projection result: ${JSON.stringify(points)}`)
    // Preserve the cross-platform array result while passing a real object through the embed bridge.
    emit(options, eventName, JSON.parse(JSON.stringify(points)) as ESObject)
  } catch (e) { debugLog(`[pow-amapall][harmony] projection failed: toScreen=${toScreen}, error=${e}`) }
}

function handleMapClick(options: AmapEmbedOptions, point: LatLng): void {
  let overlayFound = false
  circles.forEach((circle, id) => { if (!overlayFound && circle.contains(point)) { overlayFound = true; emit(options, 'overlayClick', { id: id, type: 'circle', lat: point.latitude, lng: point.longitude }) } })
  polygons.forEach((polygon, id) => { if (!overlayFound && polygon.contains(point)) { overlayFound = true; emit(options, 'overlayClick', { id: id, type: 'polygon', lat: point.latitude, lng: point.longitude }) } })
  const projection = activeMap?.getProjection(); const clicked = projection?.toScreenLocationSync(point)
  if (clicked != null && projection != null) {
    let best: UTSJSONObject | null = null; let bestDistance = 32 * 32
    massPointData.forEach((items) => { for (let i = 0; i < items.length; i++) { const item = items[i]; const lat = item.getNumber('lat'); const lng = item.getNumber('lng') ?? item.getNumber('lon'); if (lat == null || lng == null) continue; const screen = projection.toScreenLocationSync(new LatLng(lat, lng)); if (screen == null) continue; const dx = screen.x - clicked.x; const dy = screen.y - clicked.y; const distance = dx * dx + dy * dy; if (distance <= bestDistance) { bestDistance = distance; best = item } } })
    if (best != null) emit(options, 'massPointClick', best as ESObject)
  }
  emit(options, 'mapClick', { lat: point.latitude, lng: point.longitude })
}

function fitMarkers(value: string): void {
  if (activeMap == null) return
  let obj: MarkerFitPayload | null = null
  try { obj = JSON.parse(value) as MarkerFitPayload } catch (e) { console.error(`[pow-amapall][harmony] fitMarkers invalid payload: ${value}, error=${e}`); return }
  const list = obj?.markers; if (obj == null || list == null) return
  const builder = LatLngBounds.builder()
  for (let i = 0; i < list.length; i++) { const id = list[i].id; const marker = id == null ? null : markers.get(id); if (marker != null) builder.include(marker.getPosition()) }
  const bounds = builder.build(); if (bounds == null) return
  const padding = Math.max(obj.paddingLeft ?? 0, obj.paddingRight ?? 0, obj.paddingTop ?? 0, obj.paddingBottom ?? 0)
  const update = CameraUpdateFactory.newLatLngBounds(bounds, padding)
  if (obj.animated == true) activeMap.animateCamera(update); else activeMap.moveCamera(update)
}

function toggleLocation(value: string): void {
  if (activeMap == null) return
  const show = toggleValue(value)
  if (!show) { activeMap.setMyLocationEnabled(false); if (locationTimer != 0) { clearInterval(locationTimer); locationTimer = 0 }; return }
  activeMap.setMyLocationEnabled(true)
  activeMap.setLocationSource({
    activate: (listener) => {
      const update = () => geoLocationManager.getCurrentLocation({ priority: geoLocationManager.LocationRequestPriority.ACCURACY, scenario: geoLocationManager.LocationRequestScenario.UNSET, maxAccuracy: 0 }).then((location) => listener.onLocationChanged(location)).catch(() => {})
      update(); locationTimer = setInterval(update, 2000) as number
    },
    deactivate: () => { if (locationTimer != 0) { clearInterval(locationTimer); locationTimer = 0 } }
  })
}

function removeById<T>(value: string, cache: Map<string, T>, remove: (item: T) => void): void {
  const obj = coordinateOverlayPayload(value); const id = obj?.id; if (id == null) return
  const item = cache.get(id); if (item != null) { remove(item); cache.delete(id) }
}

function coordinatePoints(points: string[] | undefined): Array<LatLng> {
  const result: Array<LatLng> = []
  if (points == null) return result
  for (let i = 0; i < points.length; i++) {
    const p = points[i].split(',')
    if (p.length < 2) continue
    const lng = parseFloat(p[0]); const lat = parseFloat(p[1])
    if (!isNaN(lat) && !isNaN(lng)) result.push(new LatLng(lat, lng))
  }
  return result
}

function cameraChangePayload(map: AMap, position: CameraPosition): CameraChangePayload {
  const detail: CameraChangePayload = {
    lat: position.target.latitude,
    lng: position.target.longitude,
    centerLat: position.target.latitude,
    centerLon: position.target.longitude,
    zoom: position.zoom,
    rotation: position.bearing
  }
  try {
    const visible = map.getProjection()?.getVisibleRegion()
    if (visible != null) {
      const leftTop = visible.farLeft
      const rightBottom = visible.nearRight
      detail.leftTopLat = leftTop.latitude
      detail.leftTopLng = leftTop.longitude
      detail.rightBottomLat = rightBottom.latitude
      detail.rightBottomLng = rightBottom.longitude
    } else debugLog('[pow-amapall][harmony] camera bounds unavailable: visible region is empty')
  } catch (e) { debugLog(`[pow-amapall][harmony] camera bounds lookup failed: ${e}`) }
  return detail
}

async function drawLine(value: string): Promise<void> {
  let stage = 'start'
  let id = ''
  try {
    const map = activeMap
    if (map == null) { debugLog('[pow-amapall][harmony] drawPolyline skipped: map is not ready'); return }
    stage = 'parse-payload'
    const obj = coordinateOverlayPayload(value); id = obj?.id ?? ''
    if (obj == null || id.length == 0) { debugLog(`[pow-amapall][harmony] drawPolyline ignored: invalid id or payload=${value}`); return }
    const pts = coordinatePoints(obj.points)
    if (pts.length < 2) { debugLog(`[pow-amapall][harmony] drawPolyline ignored: id=${id}, validPoints=${pts.length}`); return }
    stage = 'new-PolylineOptions'; const opts = new PolylineOptions()
    stage = 'PolylineOptions.add-points'; for (let i = 0; i < pts.length; i++) opts.add(pts[i])
    stage = 'PolylineOptions.setWidth'; const width = obj.width; if (width != null) opts.setWidth(width)
    stage = 'PolylineOptions.setColor'; opts.setColor(color(obj.color ?? null, 0xFF3366FF))
    stage = 'PolylineOptions.setDottedLine'; if (obj.isDottedLine == true) opts.setDottedLine(true)
    stage = 'PolylineOptions.setZIndex'; const zIndex = obj.zIndex; if (zIndex != null) opts.setZIndex(zIndex)
    stage = 'PolylineOptions.setVisible'; const visible = obj.visible; if (visible != null) opts.setVisible(visible)
    debugLog(`[pow-amapall][harmony] drawPolyline options ready: id=${id}, points=${pts.length}`)
    stage = 'add-polyline'
    const previous = polylines.get(id)
    const line = map.addPolyline(opts)
    if (line == null) { debugLog(`[pow-amapall][harmony] drawPolyline returned empty overlay: id=${id}, points=${pts.length}`); return }
    previous?.remove(); polylines.set(id, line)
    debugLog(`[pow-amapall][harmony] drawPolyline added: id=${id}, points=${pts.length}`)
    if (obj.texture == null) return
    stage = 'load-texture'
    const pixelMap = await loadPixelMapFromRaw(obj.texture ?? null); if (pixelMap == null || activeMap !== map || polylines.get(id) !== line) return
    const texture = await BitmapDescriptorFactory.fromPixelMap(pixelMap); if (texture == null) return
    stage = 'replace-textured-polyline'
    opts.setCustomTexture(texture)
    const replacement = map.addPolyline(opts)
    if (replacement != null) { line.remove(); polylines.set(id, replacement) }
  } catch (e) { debugLog(`[pow-amapall][harmony] drawPolyline failed: id=${id}, stage=${stage}, error=${e}`) }
}

function updateLinePoints(value: string): void {
  const obj = coordinateOverlayPayload(value); if (obj == null) return
  const id = obj.id; if (id == null) return
  const line = polylines.get(id); if (line == null) return
  const points = coordinatePoints(obj.points)
  if (points.length < 2) { debugLog(`[pow-amapall][harmony] updatePolylinePoints ignored: id=${id}, validPoints=${points.length}`); return }
  const list = new ArrayList<LatLng>(); for (let i = 0; i < points.length; i++) list.add(points[i]); line.setPoints(list)
}

function updatePolygonPoints(value: string): void {
  const obj = coordinateOverlayPayload(value); if (obj == null) return
  const id = obj.id; if (id == null) return
  const polygon = polygons.get(id); if (polygon == null) return
  const points = coordinatePoints(obj.points)
  if (points.length < 3) { debugLog(`[pow-amapall][harmony] updatePolygonPoints ignored: id=${id}, validPoints=${points.length}`); return }
  const list = new ArrayList<LatLng>(); for (let i = 0; i < points.length; i++) list.add(points[i]); polygon.setPoints(list)
}

function drawCircle(value: string): void {
  let stage = 'start'
  let id = ''
  try {
    const map = activeMap
    if (map == null) { debugLog('[pow-amapall][harmony] drawCircle skipped: map is not ready'); return }
    stage = 'parse-payload'
    const obj = coordinateOverlayPayload(value); id = obj?.id ?? ''
    if (obj == null || id.length == 0) { debugLog(`[pow-amapall][harmony] drawCircle ignored: invalid id or payload=${value}`); return }
    const lat = obj.lat; const lng = obj.lng ?? obj.lon; const radius = obj.radius
    if (lat == null || lng == null || radius == null || radius < 0) { debugLog(`[pow-amapall][harmony] drawCircle ignored: id=${id}, lat=${lat}, lng=${lng}, radius=${radius}`); return }
    stage = 'new-CircleOptions'; const opts = new CircleOptions()
    stage = 'CircleOptions.setCenter'; opts.setCenter(new LatLng(lat, lng))
    stage = 'CircleOptions.setRadius'; opts.setRadius(radius)
    stage = 'CircleOptions.setStrokeWidth'; const lw = obj.lineWidth; if (lw != null) opts.setStrokeWidth(lw)
    stage = 'CircleOptions.setStrokeColor'; opts.setStrokeColor(color(obj.strokeColor ?? null, 0xFF000000))
    stage = 'CircleOptions.setFillColor'; opts.setFillColor(color(obj.fillColor ?? null, 0x330000FF))
    stage = 'CircleOptions.setZIndex'; const zIndex = obj.zIndex; if (zIndex != null) opts.setZIndex(zIndex)
    stage = 'CircleOptions.setVisible'; const visible = obj.visible; if (visible != null) opts.setVisible(visible)
    debugLog(`[pow-amapall][harmony] drawCircle options ready: id=${id}, center=${lng},${lat}, radius=${radius}`)
    stage = 'add-circle'
    const circle = map.addCircle(opts)
    if (circle == null) { debugLog(`[pow-amapall][harmony] drawCircle returned empty overlay: id=${id}`); return }
    circles.get(id)?.remove(); circles.set(id, circle)
    debugLog(`[pow-amapall][harmony] drawCircle added: id=${id}`)
  } catch (e) { debugLog(`[pow-amapall][harmony] drawCircle failed: id=${id}, stage=${stage}, error=${e}`) }
}

function drawPolygon(value: string): void {
  let stage = 'start'
  let id = ''
  try {
    const map = activeMap
    if (map == null) { debugLog('[pow-amapall][harmony] drawPolygon skipped: map is not ready'); return }
    stage = 'parse-payload'
    const obj = coordinateOverlayPayload(value); id = obj?.id ?? ''
    if (obj == null || id.length == 0) { debugLog(`[pow-amapall][harmony] drawPolygon ignored: invalid id or payload=${value}`); return }
    const pts = coordinatePoints(obj.points)
    if (pts.length < 3) { debugLog(`[pow-amapall][harmony] drawPolygon ignored: id=${id}, validPoints=${pts.length}`); return }
    stage = 'new-PolygonOptions'; const opts = new PolygonOptions()
    stage = 'PolygonOptions.add-points'; for (let i = 0; i < pts.length; i++) opts.add(pts[i])
    stage = 'PolygonOptions.setStrokeWidth'; const lw = obj.lineWidth; if (lw != null) opts.setStrokeWidth(lw)
    stage = 'PolygonOptions.setStrokeColor'; opts.setStrokeColor(color(obj.strokeColor ?? null, 0xFF000000))
    stage = 'PolygonOptions.setFillColor'; opts.setFillColor(color(obj.fillColor ?? null, 0x3300FF00))
    stage = 'PolygonOptions.setZIndex'; const zIndex = obj.zIndex; if (zIndex != null) opts.setZIndex(zIndex)
    stage = 'PolygonOptions.setVisible'; const visible = obj.visible; if (visible != null) opts.setVisible(visible)
    debugLog(`[pow-amapall][harmony] drawPolygon options ready: id=${id}, points=${pts.length}`)
    stage = 'add-polygon'
    const polygon = map.addPolygon(opts)
    if (polygon == null) { debugLog(`[pow-amapall][harmony] drawPolygon returned empty overlay: id=${id}, points=${pts.length}`); return }
    polygons.get(id)?.remove(); polygons.set(id, polygon)
    debugLog(`[pow-amapall][harmony] drawPolygon added: id=${id}, points=${pts.length}`)
  } catch (e) { debugLog(`[pow-amapall][harmony] drawPolygon failed: id=${id}, stage=${stage}, error=${e}`) }
}

function showHeatMap(value: string): void {
  const map = activeMap
  if (map == null) { debugLog('[pow-amapall][harmony] showHeatMap skipped: map is not ready'); return }
  let stage = 'parse-payload'
  let id = 'default'
  try {
    const payload = JSON.parse(value) as HeatMapPayload
    id = payload.id ?? id
    const sourcePoints = payload.points
    if (sourcePoints == null || sourcePoints.length == 0) { debugLog(`[pow-amapall][harmony] showHeatMap skipped: id=${id}, points are empty`); return }

    stage = 'parse-points'
    const weightedData: WeightedLatLng[] = []
    for (let i = 0; i < sourcePoints.length; i++) {
      const point = sourcePoints[i]
      if (point.lat == null || point.lng == null) { debugLog(`[pow-amapall][harmony] showHeatMap skipped point=${i}: missing lat/lng`); continue }
      const intensity = point.intensity != null && point.intensity > 0 ? point.intensity : 1
      weightedData.push(new WeightedLatLng(new LatLng(point.lat, point.lng), intensity))
    }
    if (weightedData.length == 0) { debugLog(`[pow-amapall][harmony] showHeatMap skipped: id=${id}, no valid points`); return }

    stage = 'build-provider'
    const builder = new HeatMapBuilder().weightedData(weightedData)
    const gradient = payload.gradient
    if (gradient != null && gradient.colors != null && gradient.startPoints != null) {
      const colors = gradient.colors
      const starts = gradient.startPoints
      if (colors.length != starts.length || colors.length < 2) {
        debugLog(`[pow-amapall][harmony] showHeatMap gradient ignored: id=${id}, colors=${colors.length}, startPoints=${starts.length}`)
      } else {
        const parsedColors: number[] = []
        for (let i = 0; i < colors.length; i++) parsedColors.push(color(colors[i], 0xFFFF0000))
        const normalizedColors: number[] = []
        const normalizedStarts: number[] = []
        // Keep pixels outside the heat kernel transparent instead of tinting the whole tile.
        if (starts[0] > 0) { normalizedColors.push(parsedColors[0] & 0x00FFFFFF); normalizedStarts.push(0) }
        for (let i = 0; i < starts.length; i++) {
          if (starts[i] < 0 || starts[i] > 1 || (i > 0 && starts[i] <= starts[i - 1])) {
            debugLog(`[pow-amapall][harmony] showHeatMap gradient ignored: id=${id}, invalid stop index=${i}, value=${starts[i]}`)
            normalizedStarts.length = 0
            break
          }
          normalizedColors.push(parsedColors[i])
          normalizedStarts.push(starts[i])
        }
        if (normalizedStarts.length > 0 && normalizedStarts[normalizedStarts.length - 1] < 1) {
          normalizedColors.push(parsedColors[parsedColors.length - 1])
          normalizedStarts.push(1)
        }
        if (normalizedStarts.length > 0) {
          const heatGradient = new Gradient(normalizedColors, normalizedStarts)
          if (heatGradient.n29()) builder.setGradient(heatGradient)
          debugLog(`[pow-amapall][harmony] showHeatMap gradient applied: id=${id}, valid=${heatGradient.n29()}, colors=${JSON.stringify(normalizedColors)}, startPoints=${JSON.stringify(normalizedStarts)}`)
        }
      }
    }
    if (payload.opacity != null) builder.transparency(payload.opacity)
    builder.setRadius(payload.radius ?? 30)
    const provider = builder.build()
    if (provider == null) { debugLog(`[pow-amapall][harmony] showHeatMap provider is empty: id=${id}`); return }

    stage = 'add-tile-overlay'
    const tileOptions = new TileOverlayOptions().tileProvider(provider)
    if (payload.zIndex != null) tileOptions.zIndex(payload.zIndex)
    if (payload.visible != null) tileOptions.visible(payload.visible)
    heatMaps.get(id)?.remove()
    const layer = map.addTileOverlay(tileOptions)
    if (layer == null) { debugLog(`[pow-amapall][harmony] showHeatMap returned empty tile overlay: id=${id}, points=${weightedData.length}`); return }
    heatMaps.set(id, layer)
    debugLog(`[pow-amapall][harmony] showHeatMap added: id=${id}, points=${weightedData.length}, radius=${payload.radius ?? 30}, opacity=${payload.opacity ?? 0.6}`)
  } catch (e) { debugLog(`[pow-amapall][harmony] showHeatMap failed: id=${id}, stage=${stage}, error=${e}`) }
}

function removeHeatMap(value: string): void {
  if (value.length == 0) { clearOverlay(heatMaps, (layer) => layer.remove()); debugLog('[pow-amapall][harmony] removeHeatMap removed all layers'); return }
  try {
    const payload = JSON.parse(value) as HeatMapPayload
    const id = payload.id
    if (id == null) { clearOverlay(heatMaps, (layer) => layer.remove()); debugLog('[pow-amapall][harmony] removeHeatMap removed all layers'); return }
    const layer = heatMaps.get(id)
    if (layer != null) { layer.remove(); heatMaps.delete(id) }
    debugLog(`[pow-amapall][harmony] removeHeatMap id=${id}, existed=${layer != null}`)
  } catch (e) { debugLog(`[pow-amapall][harmony] removeHeatMap failed: error=${e}`) }
}

async function addMass(value: string): Promise<void> {
  if (activeMap == null) return
  if (value.trim().startsWith('[')) {
    const groups = JSON.parse(value) as Array<UTSJSONObject>
    clearOverlay(massPoints, (m) => m.remove()); massPointData.clear()
    let grouped = false
    for (let i = 0; i < groups.length; i++) { if (groups[i].getArray<UTSJSONObject>('points') != null || groups[i].getArray<UTSJSONObject>('items') != null) { grouped = true; break } }
    if (!grouped) { await addMass(JSON.stringify({ id: '__pow_mass_default', points: groups })); return }
    for (let i = 0; i < groups.length; i++) {
      const points = groups[i].getArray<UTSJSONObject>('points') ?? groups[i].getArray<UTSJSONObject>('items')
      if (points != null && groups[i].getArray<UTSJSONObject>('points') == null) groups[i]['points'] = points
      await addMass(JSON.stringify(groups[i]))
    }
    return
  }
  const obj = jsonObject(value); const id = obj?.getString('id'); if (obj == null || id == null) return
  const raw = obj.getArray<UTSJSONObject>('points'); if (raw == null) return
  const items: MultiPointItem[] = []
  for (let i = 0; i < raw.length; i++) {
    const p = raw[i]; const lat = p.getNumber('lat'); const lng = p.getNumber('lon') ?? p.getNumber('lng')
    if (lat != null && lng != null) {
      const item = new MultiPointItem(new LatLng(lat, lng)); const pointId = p.getString('id')
      if (pointId != null) item.setCustomerId(pointId)
      const title = p.getString('title'); if (title != null) item.setTitle(title)
      const snippet = p.getString('snippet') ?? p.getString('subtitle'); if (snippet != null) item.setSnippet(snippet)
      item.setObject(p as ESObject); items.push(item)
    }
  }
  if (items.length == 0) return
  massPoints.get(id)?.remove(); const opts = new MultiPointOverlayOptions(); opts.setMultiPointItems(items)
  const anchor = obj.getString('anchor'); opts.anchor(anchor == 'bottomCenter' ? 0.5 : 0.5, anchor == 'bottomCenter' ? 1 : 0.5)
  const map = activeMap; const overlay = map.addMultiPointOverlay(opts); if (overlay == null) return
  massPoints.set(id, overlay); massPointData.set(id, raw)
  const pixelMap = await loadPixelMap(obj)
  if (pixelMap == null || activeMap !== map || massPoints.get(id) !== overlay) return
  const icon = await BitmapDescriptorFactory.fromPixelMap(pixelMap)
  if (icon == null) return
  overlay.remove(); const iconOptions = new MultiPointOverlayOptions(); iconOptions.icon(icon); iconOptions.anchor(anchor == 'bottomCenter' ? 0.5 : 0.5, anchor == 'bottomCenter' ? 1 : 0.5); iconOptions.setMultiPointItems(items)
  const replacement = map.addMultiPointOverlay(iconOptions); if (replacement != null) massPoints.set(id, replacement)
}

function updateMass(value: string): void {
  if (value.trim().startsWith('[')) { addMass(value).catch(() => {}); return }
  const obj = jsonObject(value); const id = obj?.getString('id'); if (id == null) return
  const overlay = massPoints.get(id); if (overlay == null) return
  const raw = obj?.getArray<UTSJSONObject>('points'); if (raw == null) return
  const items: MultiPointItem[] = []; for (let i = 0; i < raw.length; i++) { const p = raw[i]; const lat = p.getNumber('lat'); const lng = p.getNumber('lng') ?? p.getNumber('lon'); if (lat != null && lng != null) { const item = new MultiPointItem(new LatLng(lat, lng)); const pointId = p.getString('id'); if (pointId != null) item.setCustomerId(pointId); const title = p.getString('title'); if (title != null) item.setTitle(title); item.setObject(p as ESObject); items.push(item) } }; overlay.setItems(items); massPointData.set(id, raw)
}

function removeSomeMass(value: string): void {
  const list = value.trim().startsWith('[') ? JSON.parse(value) as Array<UTSJSONObject> : [JSON.parse(value) as UTSJSONObject]
  const ids = new Set<string>(); for (let i = 0; i < list.length; i++) { const id = list[i].getString('id'); if (id != null) ids.add(id) }
  if (ids.size == 0) return
  massPointData.forEach((raw, overlayId) => {
    const remaining = raw.filter((p) => { const id = p.getString('id'); return id == null || !ids.has(id) })
    const overlay = massPoints.get(overlayId); if (overlay == null) return
    const items: MultiPointItem[] = []; for (let i = 0; i < remaining.length; i++) { const p = remaining[i]; const lat = p.getNumber('lat'); const lng = p.getNumber('lng') ?? p.getNumber('lon'); if (lat != null && lng != null) { const item = new MultiPointItem(new LatLng(lat, lng)); const id = p.getString('id'); if (id != null) item.setCustomerId(id); item.setObject(p as ESObject); items.push(item) } }
    if (items.length == 0) { overlay.remove(); massPoints.delete(overlayId); massPointData.delete(overlayId) } else { overlay.setItems(items); massPointData.set(overlayId, remaining) }
  })
}

function handleCommand(options: AmapEmbedOptions): void {
  const command = options.command; if (command == null || command.length == 0) return
  const p = options.payload ?? ''
  debugLog(`[pow-amapall][harmony] handleCommand command=${command}, commandId=${options.commandId ?? -1}, hasMap=${activeMap != null}`)
  if (command == 'moveTo') { const o = cameraPayload(p); const lat = o?.lat; const lng = o?.lng; if (lat != null && lng != null && activeMap != null) activeMap.moveCamera(CameraUpdateFactory.newLatLng(new LatLng(lat, lng))) }
  else if (command == 'zoomTo') { const o = cameraPayload(p); const z = o?.zoomLevel; if (z != null && activeMap != null) { const before = activeMap.getCameraPosition()?.zoom ?? -1; debugLog(`[pow-amapall][harmony] zoomTo requested=${z}, before=${before}, minZoom=${activeMap.getMinZoomLevel()}, maxZoom=${activeMap.getMaxZoomLevel()}`); activeMap.moveCamera(CameraUpdateFactory.zoomTo(z)) } }
  else if (command == 'changeCameraDegree') { const o = cameraPayload(p); const d = o?.degree; if (d != null && activeMap != null) activeMap.moveCamera(CameraUpdateFactory.changeTilt(d)) }
  else if (command == 'addMarkers') addMarkers(p)
  else if (command == 'removeSomeMarkers' || command == 'removeMarkers') removeMarkers(p)
  else if (command == 'moveMarkerPosition' || command == 'updateMarker' || command == 'changeMarker') updateMarker(p)
  else if (command == 'updateMarkerCalloutContent') updateMarker(p)
  else if (command == 'changeMarkerRotate') updateMarker(p)
  else if (command == 'addMoveAnimation') moveAnimation(p)
  else if (command == 'setVisibleIncludeMarkers') fitMarkers(p)
  else if (command == 'removeAllMarkers') { stopAllMoveAnimations(); clearOverlay(markers, (m) => m.remove()); markerInfo.clear() }
  else if (command == 'drawPolyline') drawLine(p)
  else if (command == 'updatePolylinePoints') updateLinePoints(p)
  else if (command == 'removePolyline') removeById(p, polylines, (m) => m.remove())
  else if (command == 'removeAllPolylines') clearOverlay(polylines, (m) => m.remove())
  else if (command == 'drawCircle') drawCircle(p)
  else if (command == 'removeCircle') removeById(p, circles, (m) => m.remove())
  else if (command == 'removeAllCircles') clearOverlay(circles, (m) => m.remove())
  else if (command == 'drawPolygon') drawPolygon(p)
  else if (command == 'updatePolygonPoints') updatePolygonPoints(p)
  else if (command == 'removePolygon') removeById(p, polygons, (m) => m.remove())
  else if (command == 'removeAllPolygons') clearOverlay(polygons, (m) => m.remove())
  else if (command == 'showHeatMap') showHeatMap(p)
  else if (command == 'removeHeatMap') removeHeatMap(p)
  else if (command == 'addMassPoints') addMass(p)
  else if (command == 'updateMassPoints') updateMass(p)
  else if (command == 'removeSomeMassPoints') removeSomeMass(p)
  else if (command == 'removeAllMassPoints') { clearOverlay(massPoints, (m) => m.remove()); massPointData.clear() }
  else if (command == 'setCustomMapStyle' && activeMap != null) { const o = jsonObject(p); const style = new CustomMapStyleOptions(); const id = o?.getString('styleId'); if (id != null) style.setStyleId(id); const dataPath = o?.getString('styleData') ?? o?.getString('styleDataPath'); if (dataPath != null) style.setStyleDataPath(dataPath); const extraPath = o?.getString('styleExtraData') ?? o?.getString('styleExtraPath'); if (extraPath != null) style.setStyleExtraPath(extraPath); const texturePath = o?.getString('styleTextureData') ?? o?.getString('styleTexturePath'); if (texturePath != null) style.setStyleTexturePath(texturePath); const enabled = o?.getBoolean('enabled') ?? o?.getBoolean('enable'); if (enabled != null) style.setEnable(enabled); activeMap.setCustomMapStyle(style) }
  else if (command == 'setMapType') applyMapType(p, `command:${options.commandId ?? -1}`)
  else if (command == 'showTraffic' && activeMap != null) {
    const enabled = toggleValue(p)
    try {
      debugLog(`[pow-amapall][harmony] showTraffic enabled=${enabled}`)
      activeMap.setTrafficEnabled(enabled)
      debugLog(`[pow-amapall][harmony] showTraffic applied=${enabled}`)
    } catch (e) { console.error(`[pow-amapall][harmony] showTraffic failed: ${e}`) }
  }
  else if (command == 'showMapPoi' && activeMap != null) {
    const enabled = toggleValue(p)
    try {
      debugLog(`[pow-amapall][harmony] showMapPoi enabled=${enabled}`)
      activeMap.showMapText(enabled)
      debugLog(`[pow-amapall][harmony] showMapPoi applied=${enabled}`)
    } catch (e) { console.error(`[pow-amapall][harmony] showMapPoi failed: ${e}`) }
  }
  else if (command == 'showMyLocation') toggleLocation(p)
  else if (command == 'setMyLocationIcon') setMyLocationIcon(p)
  else if (command == 'addMarkersWithHorizontalCallout') addMarkers(p)
  else if (command == 'addUrlTileOverlay' && activeMap != null) { const o = jsonObject(p); const id = o?.getString('id') ?? 'default'; const url = o?.getString('url') ?? o?.getString('urlTemplate'); if (url != null) { tiles.get(id)?.remove(); const overlay = activeMap.addTileOverlay(new TileOverlayOptions().tileProvider(new AmapUrlTileProvider(url))); if (overlay != null) tiles.set(id, overlay) } }
  else if (command == 'removeUrlTileOverlay') { const o = jsonObject(p); const id = o?.getString('id'); if (id != null) { tiles.get(id)?.remove(); tiles.delete(id) } else clearOverlay(tiles, (m) => m.remove()) }
  else if (command == 'addTileOverlay') { const o = jsonObject(p); const id = o?.getString('id') ?? 'default'; const url = o?.getString('url') ?? o?.getString('urlTemplate'); if (url != null && activeMap != null) { const overlay = activeMap.addTileOverlay(new TileOverlayOptions().tileProvider(new AmapUrlTileProvider(url))); if (overlay != null) tiles.set(id, overlay) } }
  else if (command == 'removeTileOverlay') { const o = jsonObject(p); const id = o?.getString('id'); if (id != null) { tiles.get(id)?.remove(); tiles.delete(id) } }
  else if (command == 'mapScreenshot') screenshot(options)
  else if (command == 'setMinAndZoomLevel' && activeMap != null) { const o = cameraPayload(p); const min = o?.min; const max = o?.max; if (min != null) activeMap.setMinZoomLevel(min); if (max != null) activeMap.setMaxZoomLevel(max) }
  else if (command == 'showCompassBtn' && activeMap != null) activeMap.getUiSettings()?.setCompassEnabled(toggleValue(p))
  else if (command == 'showZoomBtn' && activeMap != null) activeMap.getUiSettings()?.setZoomControlsEnabled(toggleValue(p))
  else if (command == 'showScaleSize' && activeMap != null) activeMap.getUiSettings()?.setScaleControlsEnabled(toggleValue(p))
  else if (command == 'showMyLocationBtn' && activeMap != null) activeMap.getUiSettings()?.setMyLocationButtonEnabled(toggleValue(p))
  else if (command == 'hideLogo' && activeMap != null) activeMap.getUiSettings()?.h52(false)
  else if (command == 'enableZoomGesture' && activeMap != null) { const enabled = toggleValue(p, true); activeMap.getUiSettings()?.setZoomGesturesEnabled(enabled); debugLog(`[pow-amapall][harmony] zoom gesture command requested=${enabled}, applied=${activeMap.getUiSettings()?.isZoomGesturesEnabled() ?? 'unknown'}`) }
  else if (command == 'enableScrollGesture' && activeMap != null) activeMap.getUiSettings()?.setScrollGesturesEnabled(toggleValue(p, true))
  else if (command == 'enableTiltGesture' && activeMap != null) activeMap.getUiSettings()?.setTiltGesturesEnabled(toggleValue(p, true))
  else if (command == 'enableRotateGesture' && activeMap != null) activeMap.getUiSettings()?.setRotateGesturesEnabled(toggleValue(p, true))
  else if (command == 'changeLanguage' && activeMap != null) { const lang = cameraPayload(p)?.switchToLanguage; activeMap.setMapLanguage(lang == '中' ? 'zh_cn' : 'en') }
  else if (command == 'getCameraInfo' && activeMap != null) { const camera = activeMap.getCameraPosition(); if (camera != null) emit(options, 'cameraInfo', { lon: camera.target.longitude, lat: camera.target.latitude, zoom: camera.zoom, rotation: camera.bearing }) }
  else if (command == 'clearOverlays' && activeMap != null) activeMap.clear(true)
  else if (command == 'getScreenPointByLngLat') projection(p, true, options)
  else if (command == 'getLngLatByScreenPoint') projection(p, false, options)
  else emit(options, 'maperror', { error: 'Unsupported map command: ' + command })
}

@Component
struct AmapNativeView {
  @Prop options: AmapEmbedOptions
  private mapName: string = ''
  private callback: ((mapView?: MapView, mapViewName?: string) => void) | null = null
  private lastCommandId: number = -1

  aboutToAppear(): void {
    try { mapContext = this.getUIContext().getHostContext() as common.UIAbilityContext } catch (_e) { mapContext = null }
    viewCounter += 1; this.mapName = this.options.mapViewName ?? ('pow-amapall-' + viewCounter)
    this.callback = (view, name) => { if (view == null || name != this.mapName) return; activeMapView = view; activeMapOptions = this.options; view.onCreate(); view.getMapAsync((map) => {
      activeMap = map
      cameraChangeCount = 0
      lastCameraWillEmitAt = 0
      resetPinchDiag()
      diagGestureListenerEnabled = false
      const uiSettings = map.getUiSettings()
      uiSettings?.setZoomGesturesEnabled(true)
      debugLog(`[pow-amapall][harmony] map ready, render=DISPLAY(stack), zoomGestures=${uiSettings?.isZoomGesturesEnabled() ?? 'na'}, minZoom=${map.getMinZoomLevel()}, maxZoom=${map.getMaxZoomLevel()}, scroll=${uiSettings?.isScrollGesturesEnabled() ?? 'na'}, rotate=${uiSettings?.isRotateGesturesEnabled() ?? 'na'}, tilt=${uiSettings?.isTiltGesturesEnabled() ?? 'na'}`)
      const pending = pendingMapTypePayload
      pendingMapTypePayload = null
      if (pending != null) applyMapType(pending, 'pending')
      const c = center(this.options.center)
      if (c != null) map.moveCamera(CameraUpdateFactory.newLatLngZoom(c, this.options.zoomLevel ?? 10))
      map.setOnMarkerClickListener((marker) => {
        const info = markerInfo.get(marker.getId())
        if (info != null) emit(this.options, 'markerClick', info as ESObject)
        return true
      })
      map.setOnMarkerDragListener(new OnMarkerDragListener(
        (m) => emit(this.options, 'markerDrag', { state: 'start', id: m.getId() }),
        (m) => emit(this.options, 'markerDrag', { state: 'dragging', id: m.getId() }),
        (m) => emit(this.options, 'markerDrag', { state: 'end', id: m.getId() })
      ))
      map.setOnMapTouchListener((event) => {
        const count = event.touches.length
        const prev = diagTouchCount
        diagTouchCount = count
        const zoomNow = map.getCameraPosition()?.zoom ?? -1
        const now = Date.now()
        if (count >= 2 && prev < 2) {
          diagPinchStartedAt = now
          diagCameraDuringPinch = 0
          diagLastZoom = zoomNow
          diagLastZoomAt = now
          diagStallLogged = false
          logPinchDiag('PINCH_START', map, `touchType=${event.type}`)
          startPinchDiagTimer(map)
        } else if (count < 2 && prev >= 2) {
          logPinchDiag('PINCH_END', map, `touchType=${event.type}, durationMs=${now - diagPinchStartedAt}, finalZoom=${zoomNow}`)
          if (diagPinchTimer != 0) {
            clearInterval(diagPinchTimer)
            diagPinchTimer = 0
          }
          diagCameraDuringPinch = 0
          diagStallLogged = false
        } else if (count != prev) {
          logPinchDiag('TOUCH_COUNT', map, `touchType=${event.type}, prev=${prev}`)
        }
        // 双指按住期间用 touch 抽样检测：相机回调若已停，这里仍能发现 zoom 卡住
        if (count >= 2) {
          if (diagLastZoom >= 0 && Math.abs(zoomNow - diagLastZoom) >= 0.0001) {
            diagLastZoom = zoomNow
            diagLastZoomAt = now
            diagStallLogged = false
          }
        }
      })
      // 故意不调用 setAMapGestureListener：此前传入 GestureEvent 回调与官方 AMapGestureListener 类 API 不符，疑似干扰原生捏合
      map.setOnMapClickListener((p) => handleMapClick(this.options, p))
      map.setOnCameraChangeListener(new OnCameraChangeListener((p: CameraPosition) => {
        cameraChangeCount += 1
        noteCameraDuringPinch(map, p.zoom)
        const now = Date.now()
        if (cameraChangeCount == 1 || now - lastCameraWillEmitAt >= cameraEventIntervalMs) {
          lastCameraWillEmitAt = now
          if (diagTouchCount >= 2 && (diagCameraDuringPinch <= 3 || diagCameraDuringPinch % 10 == 0)) {
            logPinchDiag('CAMERA_CHANGING', map, `count=${cameraChangeCount}`)
          }
          emit(this.options, 'regionWillChange', cameraChangePayload(map, p))
        }
      }, (p: CameraPosition) => {
        if (diagTouchCount >= 2) {
          logPinchDiag('CAMERA_FINISH_DURING_PINCH', map, `count=${cameraChangeCount}`)
        }
        emit(this.options, 'regionDidChange', cameraChangePayload(map, p))
        cameraChangeCount = 0
        lastCameraWillEmitAt = 0
      }))
      syncTianditu(this.options)
      emit(this.options, 'maploaded', { ready: true })
      handleCommand(this.options)
    })
    }
    MapViewManager.getInstance().registerMapViewCreatedCallback(this.callback)
  }

  aboutToUpdate(): void { syncTianditu(this.options); const id = this.options.commandId ?? -1; if (id != this.lastCommandId) { debugLog(`[pow-amapall][harmony] options updated command=${this.options.command ?? ''}, commandId=${id}`); this.lastCommandId = id; handleCommand(this.options) } }
  aboutToDisappear(): void { if (this.callback != null) MapViewManager.getInstance().unregisterMapViewCreatedCallback(this.callback); stopAllMoveAnimations(); activeMapView?.onDestroy(); activeMap = null; activeMapView = null; activeMapOptions = null; mapContext = null; tiandituSignature = ''; pendingMapTypePayload = null; cameraChangeCount = 0; lastCameraWillEmitAt = 0; resetPinchDiag(); clearOverlay(markers, (m) => m.remove()); markerInfo.clear(); clearOverlay(polylines, (m) => m.remove()); clearOverlay(circles, (m) => m.remove()); clearOverlay(polygons, (m) => m.remove()); clearOverlay(heatMaps, (m) => m.remove()); clearOverlay(massPoints, (m) => m.remove()); massPointData.clear(); clearOverlay(tiles, (m) => m.remove()) }
  build(): void {
    // DISPLAY 走 stackChildren（非同层），原生捏合才能稳定收到完整多指序列。
    // TEXTURE 同层依赖 WebView postTouchEvent，捏合中途常被 Web 侧抢走导致 zoom 停住。
    MapViewComponent({ mapViewName: this.mapName })
      .width(this.options.width)
      .height(this.options.height)
      .position({ x: this.options.x, y: this.options.y })
      .visibility(this.options.visibility)
  }
}

@Builder
export function buildAmapNative(options: AmapEmbedOptions): void { AmapNativeView({ options: options }) }

defineNativeEmbed<AmapEmbedOptions>('pow-amapall', {
  builder: buildAmapNative,
  // 非同层：stackChildren。同层 TEXTURE 下高德捏合会被 ArkWeb 手势转发打断。
  nodeRenderType: NodeRenderType.RENDER_TYPE_DISPLAY
})
