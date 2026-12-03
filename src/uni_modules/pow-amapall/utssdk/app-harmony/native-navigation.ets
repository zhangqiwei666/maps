import { NativeEmbedBuilderOptions, NativeEmbedEvent, defineNativeEmbed } from '@dcloudio/uni-app-runtime'
import {
  AMapNaviComponent, AMapCarInfo, AmapNaviType, NaviType,
  IAMapNavi, IAMapNaviListener, IAMapCalcRouteResult, IAMapNaviLocation,
  INaviInfo, INaviPoi, IAmapNaviParams, NaviLatLng, AMapNaviPath,
  AMapNaviPathGroup, AMapNaviIndependentRouteListener, NaviPoi
} from '@amap/amap_lbs_navi'
import { ArrayList } from '@kit.ArkTS'
import { NodeRenderType } from '@kit.ArkUI'
import { debugLog } from './native-map.ets'

interface NaviCoordinateOption { latitude?: number; longitude?: number; lat?: number; lng?: number; lon?: number }
interface NaviPointOption extends NaviCoordinateOption { coordinate?: NaviCoordinateOption }
interface NaviCarOption {
  type?: string | number; carType?: string | number; number?: string; carNumber?: string
  restriction?: boolean; height?: string | number; vehicleHeight?: string | number
  weight?: string | number; vehicleLoad?: string | number; width?: string | number
  vehicleWidth?: string | number; length?: string | number; vehicleLength?: string | number
  axis?: string | number; vehicleAxis?: string | number; vehicleLoadSwitch?: boolean
}
interface NaviRoutePoints { from: ArrayList<NaviLatLng>; to: ArrayList<NaviLatLng>; via: ArrayList<NaviLatLng> }
interface RouteSelectionPayload { routeId?: number; selectedRouteId?: number }
interface NaviPathPayload { pathId: number; distance: number; duration: number; tollCost: number }
interface NaviCallbackPayload {
  event?: string; success?: boolean; status?: string; message?: string; type?: string | number
  errorCode?: number; routeIds?: number[]; selectedRouteId?: number; routeId?: number; routeIndex?: number; paths?: NaviPathPayload[]
  path?: ESObject | null; lat?: number; lng?: number; speed?: number; bearing?: number
  curRoadName?: string; nextRoadName?: string; remainDistance?: number; remainTime?: number
  curSpeed?: number; text?: string; reason?: string
}

export interface AmapNavigationEmbedOptions extends NativeEmbedBuilderOptions {
  naviType?: string
  naviMode?: string
  start?: NaviPointOption
  end?: NaviPointOption
  via?: Array<NaviPointOption>
  carInfo?: NaviCarOption
  strategy?: number
  selectedRouteIndex?: number
  startNaviDirectly?: boolean
  command?: string
  commandId?: number
  payload?: string
}

let sharedNavigation: IAMapNavi | null = null

export function setAmapNavigationInstance(navi: IAMapNavi | null): void {
  sharedNavigation = navi
}

function emit(options: AmapNavigationEmbedOptions, name: string, detail?: ESObject): void {
  let callback = options.on?.get(name)
  if (callback == null && options.on != null) {
    const expected = name.trim().toLowerCase().split('-').join('').split('_').join('')
    options.on.forEach((candidate, key) => {
      const normalized = key.trim().toLowerCase().replace(/^on:/, '').replace(/^on/, '').split('-').join('').split('_').join('')
      if (callback == null && normalized == expected) callback = candidate
    })
  }
  if (callback != null) {
    try {
      debugLog(`[pow-amapall][harmony][navi] emit event=${name}, detail=${JSON.stringify(detail ?? {})}`)
    } catch (e) {
      debugLog(`[pow-amapall][harmony][navi] emit detail stringify failed: event=${name}, error=${e}`)
    }
    try {
      callback({ detail: detail } as NativeEmbedEvent)
    } catch (e) {
      // A page callback must not prevent the native navigation state machine
      // from continuing. This is especially important while a route result
      // contains a large path payload.
      debugLog(`[pow-amapall][harmony][navi] page callback failed: event=${name}, error=${e}`)
    }
  } else debugLog(`[pow-amapall][harmony][navi] event skipped: ${name}, no page callback`)
}

function naviType(value: string | undefined): AmapNaviType {
  if (value == 'walk') return AmapNaviType.Walk
  if (value == 'ride') return AmapNaviType.Ride
  return AmapNaviType.Driver
}

function naviMode(value: string | undefined): NaviType {
  return value == 'gps' || value == 'GPS' ? NaviType.GPS : NaviType.EMULATOR
}

function routeId(value: string | undefined): number | null {
  if (value == null || value.length == 0) return null
  try {
    const parsed = JSON.parse(value) as number | RouteSelectionPayload
    if (typeof parsed == 'number') return parsed
    return parsed.routeId ?? parsed.selectedRouteId ?? null
  } catch (_e) { return null }
}

function coordinate(value: NaviPointOption | null, fallbackLat: number, fallbackLng: number): NaviLatLng {
  const source = value?.coordinate ?? value
  const lat = source?.latitude ?? source?.lat ?? fallbackLat
  const lng = source?.longitude ?? source?.lng ?? source?.lon ?? fallbackLng
  return new NaviLatLng(lat, lng)
}

function componentPoi(value: NaviPointOption | undefined, fallbackLat: number, fallbackLng: number): INaviPoi {
  return { coordinate: coordinate(value ?? null, fallbackLat, fallbackLng) }
}

function routePointList(options: AmapNavigationEmbedOptions): NaviRoutePoints {
  const from = new ArrayList<NaviLatLng>(); const to = new ArrayList<NaviLatLng>(); const via = new ArrayList<NaviLatLng>()
  from.add(coordinate(options.start ?? null, 39.909187, 116.397455))
  to.add(coordinate(options.end ?? null, 39.917839, 116.397029))
  const way = options.via
  if (way != null) for (let i = 0; i < way.length; i++) via.add(coordinate(way[i], 0, 0))
  return { from, to, via }
}

function coordinateSummary(options: AmapNavigationEmbedOptions): string {
  const points = routePointList(options)
  const from = points.from.length > 0 ? points.from[0] : null
  const to = points.to.length > 0 ? points.to[0] : null
  return `from=${from?.getLatitude()},${from?.getLongitude()}, to=${to?.getLatitude()},${to?.getLongitude()}, via=${points.via.length}`
}

function setCarInfo(navi: IAMapNavi, raw: NaviCarOption | undefined): void {
  if (raw == null) return
  try {
    const car = new AMapCarInfo()
    const type = raw.type ?? raw.carType
    if (type != null) car.setCarType(String(type))
    if (raw.number != null || raw.carNumber != null) car.setCarNumber(String(raw.number ?? raw.carNumber))
    if (raw.restriction != null) car.setRestriction(Boolean(raw.restriction))
    if (raw.height != null || raw.vehicleHeight != null) car.setVehicleHeight(String(raw.height ?? raw.vehicleHeight))
    if (raw.weight != null || raw.vehicleLoad != null) car.setVehicleLoad(String(raw.weight ?? raw.vehicleLoad))
    if (raw.width != null || raw.vehicleWidth != null) car.setVehicleWidth(String(raw.width ?? raw.vehicleWidth))
    if (raw.length != null || raw.vehicleLength != null) car.setVehicleLength(String(raw.length ?? raw.vehicleLength))
    if (raw.axis != null || raw.vehicleAxis != null) car.setVehicleAxis(String(raw.axis ?? raw.vehicleAxis))
    if (raw.vehicleLoadSwitch != null) car.setVehicleLoadSwitch(Boolean(raw.vehicleLoadSwitch))
    navi.setCarInfo(car)
  } catch (e) { console.error(`[pow-amapall] set Harmony carInfo failed: ${e}`) }
}

function pathSummary(path: AMapNaviPath | null): ESObject | null {
  if (path == null) return null
  try {
    const points: string[] = []
    const coords = path.getCoordList()
    if (coords != null) for (let i = 0; i < coords.length; i++) points.push(`${coords[i].getLongitude()},${coords[i].getLatitude()}`)
    return { pathId: path.getPathid(), distance: path.getAllLength(), duration: path.getAllTime(), tollCost: path.getTollCost(), points: points }
  } catch (e) {
    debugLog(`[pow-amapall][harmony][navi] path summary failed: error=${e}`)
    try {
      return { pathId: path.getPathid(), distance: path.getAllLength(), duration: path.getAllTime(), tollCost: path.getTollCost(), points: [] }
    } catch (fallbackError) {
      debugLog(`[pow-amapall][harmony][navi] path summary fallback failed: error=${fallbackError}`)
      return null
    }
  }
}

@Component
struct AmapNavigationNativeView {
  @Prop options: AmapNavigationEmbedOptions
  private navi: IAMapNavi | null = null
  private listener: IAMapNaviListener | null = null
  private lastCommandId: number = -1
  private independentPathGroup: AMapNaviPathGroup | null = null
  private selectedRouteIndex: number = 0
  private routeRequestDispatched: boolean = false
  private navigationStarted: boolean = false

  private send(event: string, detail: NaviCallbackPayload = {}): void {
    try {
      detail.event = event
      debugLog(`[pow-amapall][harmony][navi] send begin event=${event}`)
      emit(this.options, 'naviCallback', detail)
      debugLog(`[pow-amapall][harmony][navi] send end event=${event}`)
    } catch (e) {
      debugLog(`[pow-amapall][harmony][navi] send failed event=${event}, error=${e}`)
    }
  }

  private setup(): void {
    try {
      this.navi = sharedNavigation
      debugLog(`[pow-amapall][harmony][navi] setup, sharedNavigation=${this.navi != null}`)
      if (this.navi == null) { this.send('initNavi', { success: false, message: '请先调用 setAmapKey 初始化导航 SDK' }); return }
      this.listener = {
        onInitNaviSuccess: () => { debugLog('[pow-amapall][harmony][navi] SDK init success'); this.send('initNavi', { success: true }) },
        onInitNaviFailure: () => { debugLog('[pow-amapall][harmony][navi] SDK init failure'); this.send('initNavi', { success: false }) },
        onEyrieInitFinished: () => {
          debugLog('[pow-amapall][harmony][navi] native view loaded')
          this.send('naviViewLoaded', { status: 'loaded' })
          // nvue embed option updates can be dropped after the native view is
          // mounted. Start the route request from the native ready callback.
          if (!this.routeRequestDispatched) {
            this.routeRequestDispatched = true
            const kind = this.options.naviType == 'walk' ? 'walk' : (this.options.naviType == 'ride' ? 'ride' : (this.options.naviType == 'truck' ? 'truck' : 'drive'))
            debugLog(`[pow-amapall][harmony][navi] native ready starts route, kind=${kind}`)
            this.calculate(kind)
          }
        },
        onStartNavi: (type: number) => { debugLog(`[pow-amapall][harmony][navi] SDK onStartNavi type=${type}`); this.send('startNavi', { type: type == NaviType.GPS ? 'GPS' : 'EMULATOR' }) },
        onStopNavi: () => this.send('stopNavi', { status: 'stopped' }),
        onCalculateRouteSuccess: (result: IAMapCalcRouteResult | null) => {
          const ids: number[] = []; if (result?.routeId != null) for (let i = 0; i < result.routeId.length; i++) ids.push(result.routeId[i])
          debugLog(`[pow-amapall][harmony][navi] route success, ids=${JSON.stringify(ids)}`)
          this.send('calculateRoute', { success: true, routeIds: ids, selectedRouteId: ids.length > 0 ? ids[0] : undefined, path: pathSummary(this.navi?.getNaviPath() ?? null) })
        },
        onCalculateRouteFailureForResult: (result: IAMapCalcRouteResult | null) => { debugLog(`[pow-amapall][harmony][navi] route failure, code=${result?.errorCode ?? -1}, detail=${result?.errorDescription ?? result?.errorDetail ?? ''}`); this.send('calculateRoute', { success: false, errorCode: result?.errorCode ?? -1, message: result?.errorDescription ?? result?.errorDetail ?? '算路失败' }) },
        onLocationChange: (location: IAMapNaviLocation | null) => {
          const c = location?.coord; if (c == null || location == null) return
          debugLog(`[pow-amapall][harmony][navi] location, lat=${c.getLatitude()}, lng=${c.getLongitude()}, speed=${location.speed}`)
          this.send('locationChange', { lat: c.getLatitude(), lng: c.getLongitude(), speed: location.speed, bearing: location.bearing })
        },
        onNaviInfoUpdate: (info: INaviInfo) => { debugLog(`[pow-amapall][harmony][navi] info, distance=${info.mRouteRemainDis}, time=${info.mRouteRemainTime}, road=${info.mCurRoadName ?? ''}`); this.send('naviInfoUpdate', { curRoadName: info.mCurRoadName ?? '', nextRoadName: info.mNextRoadName ?? '', remainDistance: info.mRouteRemainDis, remainTime: info.mRouteRemainTime, curSpeed: info.currentSpeed }) },
        onGetNavigationTextAndType: (text: string | null, type: number) => this.send('naviText', { text: text ?? '', type: type }),
        onArriveDestination: () => this.send('arriveDestination', { status: 'arrived' }),
        onReCalculateRouteForYaw: () => this.send('recalculateRoute', { reason: 'yaw' }),
        onReCalculateRouteForTrafficJam: () => this.send('recalculateRoute', { reason: 'traffic' })
      }
      this.navi.addAMapNaviListener(this.listener)
      this.send('initNavi', { success: true })
      debugLog('[pow-amapall][harmony][navi] setup completed')
    } catch (e) { debugLog(`[pow-amapall][harmony][navi] setup failed: ${e}`); this.send('initNavi', { success: false, message: (e as Error).message }) }
  }

  private calculate(kind: string): void {
    if (this.navi == null) { this.send('error', { message: '导航实例未初始化' }); return }
    const points = routePointList(this.options); const strategy = this.options.strategy ?? 10
    debugLog(`[pow-amapall][harmony][navi] calculate request, kind=${kind}, strategy=${strategy}, ${coordinateSummary(this.options)}`)
    setCarInfo(this.navi, this.options.carInfo)
    if (kind == 'drive' || kind == 'truck') {
      this.selectedRouteIndex = Math.max(0, Math.floor(this.options.selectedRouteIndex ?? 0))
      const fromPoi = new NaviPoi('起点', points.from[0], '')
      const toPoi = new NaviPoi('终点', points.to[0], '')
      const wayPoints = new ArrayList<NaviPoi>()
      const via = this.options.via
      if (via != null) for (let i = 0; i < via.length; i++) wayPoints.add(new NaviPoi('', coordinate(via[i], 0, 0), ''))
      const observer: AMapNaviIndependentRouteListener = {
        onIndependentCalculateSuccess: (group: AMapNaviPathGroup) => {
          try {
            debugLog('[pow-amapall][harmony][navi] independent route callback begin')
            this.independentPathGroup = group
            const pathCount = group.getPathCount()
            if (pathCount <= 0) { this.send('calculateRoute', { success: false, message: '未找到可用路线' }); return }
            const selectedIndex = Math.min(this.selectedRouteIndex, pathCount - 1)
            const selectedPath = group.getPath(selectedIndex)
            const selectedRouteId = 12 + selectedIndex
            const selected = group.selectRouteWithIndex(selectedRouteId)
            const routeIds: number[] = []
            const paths: NaviPathPayload[] = []
            for (let i = 0; i < pathCount; i++) {
              const path = group.getPath(i)
              const routeId = 12 + i
              routeIds.push(routeId)
              if (path != null) paths.push({ pathId: routeId, distance: path.getAllLength(), duration: path.getAllTime(), tollCost: path.getTollCost() })
            }
            debugLog(`[pow-amapall][harmony][navi] independent route success, count=${pathCount}, selectedIndex=${selectedIndex}, routeId=${selectedRouteId}, selected=${selected}, distance=${selectedPath?.getAllLength() ?? -1}, duration=${selectedPath?.getAllTime() ?? -1}`)
            const summary: ESObject | null = pathSummary(selectedPath)
            debugLog('[pow-amapall][harmony][navi] route success before calculateRoute callback')
            this.send('calculateRoute', { success: true, routeIds: routeIds, selectedRouteId: selectedRouteId, routeIndex: selectedIndex, paths: paths, path: summary })
            debugLog('[pow-amapall][harmony][navi] route success after calculateRoute callback')
            // Populate the page summary card immediately; live navigation updates
            // will replace these totals once the route starts moving.
            debugLog('[pow-amapall][harmony][navi] route success before naviInfo callback')
            this.send('naviInfoUpdate', { curRoadName: '', nextRoadName: '', remainDistance: selectedPath?.getAllLength() ?? 0, remainTime: selectedPath?.getAllTime() ?? 0, curSpeed: 0 })
            debugLog('[pow-amapall][harmony][navi] route success after naviInfo callback')
            debugLog('[pow-amapall][harmony][navi] route success scheduling start')
            setTimeout(() => {
              try {
                if (!this.navigationStarted) {
                  const mode = naviMode(this.options.naviMode)
                  debugLog(`[pow-amapall][harmony][navi] route ready starts navigation, mode=${mode}`)
                  const started = this.startNavigation(mode)
                  debugLog(`[pow-amapall][harmony][navi] route ready start result=${started}`)
                }
              } catch (e) {
                debugLog(`[pow-amapall][harmony][navi] route ready start failed: error=${e}`)
              }
            }, 150)
          } catch (e) {
            debugLog(`[pow-amapall][harmony][navi] independent route callback failed: error=${e}`)
            this.send('error', { message: `路线结果处理失败: ${e}` })
          }
        },
        onIndependentCalculateFail: (result) => {
          debugLog(`[pow-amapall][harmony][navi] independent route failure, code=${result.errorCode}, detail=${result.errorDescription ?? result.errorDetail ?? ''}`)
          this.send('calculateRoute', { success: false, errorCode: result.errorCode, message: result.errorDescription ?? result.errorDetail ?? '算路失败' })
        }
      }
      const started = this.navi.independentCalculateRoute(fromPoi, toPoi, wayPoints, strategy, AmapNaviType.Driver, observer)
      debugLog(`[pow-amapall][harmony][navi] independent route dispatched, started=${started}`)
      if (!started) this.send('calculateRoute', { success: false, message: '发起独立算路失败', type: kind })
      return
    }
    this.routeRequestDispatched = true
    let started = false
    if (kind == 'walk') started = this.navi.calculateWalkRouteLatLng(points.from[0], points.to[0], points.via)
    else if (kind == 'ride') started = this.navi.calculateRideRouteLatLng(points.from[0], points.to[0], points.via)
    else started = this.navi.calculateDriveRoute(points.from, points.to, points.via, strategy)
    debugLog(`[pow-amapall][harmony][navi] calculate dispatched, started=${started}`)
    if (!started) this.send('calculateRoute', { success: false, message: '发起算路失败', type: kind })
  }

  private command(name: string, payload: string): void {
    if (name == 'calculateDriveRoute') this.calculate('drive')
    else if (name == 'calculateWalkRoute') this.calculate('walk')
    else if (name == 'calculateRideRoute') this.calculate('ride')
    else if (name == 'calculateTruckRoute') this.calculate('truck')
    else if (name == 'selectRoute') {
      const id = routeId(payload)
      if (id != null && this.navi?.selectRouteId(id)) this.send('routeSelected', { routeId: id })
      else this.send('error', { message: '选中路线失败' })
    } else if (name == 'startGPSNavi') {
      const started = this.startNavigation(NaviType.GPS)
      debugLog(`[pow-amapall][harmony][navi] start GPS, started=${started}`)
      if (!started) this.send('error', { message: '启动GPS导航失败' })
    } else if (name == 'startEmulatorNavi') {
      const started = this.startNavigation(NaviType.EMULATOR)
      debugLog(`[pow-amapall][harmony][navi] start emulator, started=${started}`)
      if (!started) this.send('error', { message: '启动模拟导航失败' })
    } else if (name == 'startNavi') {
      if (this.navi?.startNavi(naviMode(this.options.naviMode) as number) !== true) this.send('error', { message: '启动导航失败' })
    } else if (name == 'stopNavi') { this.navi?.stopNavi(); this.send('stopNavi', { status: 'stopped' }) }
    else this.send('error', { message: `Unsupported navigation command: ${name}` })
  }

  private startNavigation(mode: NaviType): boolean {
    if (this.navi == null) return false
    if (this.navigationStarted) return true
    if (this.independentPathGroup != null) {
      const pathCount = this.independentPathGroup.getPathCount()
      if (pathCount <= 0) return false
      const routeIndex = Math.min(this.selectedRouteIndex, pathCount - 1)
      const routeId = 12 + routeIndex
      const selected = this.independentPathGroup.selectRouteWithIndex(routeId)
      debugLog(`[pow-amapall][harmony][navi] start with route group, mode=${mode}, index=${routeIndex}, routeId=${routeId}, selected=${selected}, mainPathIndex=${this.independentPathGroup.getMainPathIndex()}`)
      this.navi.stopNavi()
      const navi = this.navi
      const group = this.independentPathGroup
      this.navigationStarted = true
      setTimeout(() => {
        try {
          debugLog(`[pow-amapall][harmony][navi] start with route group invoking, mode=${mode}`)
          const started = navi.startNaviWithPath(mode as number, group)
          debugLog(`[pow-amapall][harmony][navi] start with route group dispatched, started=${started}`)
          if (!started) {
            this.navigationStarted = false
            this.send('error', { message: mode == NaviType.GPS ? '启动GPS导航失败' : '启动模拟导航失败' })
          }
        } catch (e) {
          this.navigationStarted = false
          debugLog(`[pow-amapall][harmony][navi] start with route group failed: error=${e}`)
          this.send('error', { message: `${mode == NaviType.GPS ? '启动GPS导航失败' : '启动模拟导航失败'}: ${e}` })
        }
      }, 120)
      return true
    }
    try {
      const started = this.navi.startNavi(mode as number)
      if (started) this.navigationStarted = true
      return started
    } catch (e) {
      debugLog(`[pow-amapall][harmony][navi] start navigation failed: error=${e}`)
      return false
    }
  }

  aboutToAppear(): void {
    debugLog(`[pow-amapall][harmony][navi] appear, type=${this.options.naviType ?? 'drive'}, mode=${this.options.naviMode ?? 'emulator'}`)
    this.setup()
  }
  aboutToUpdate(): void {
    const id = this.options.commandId ?? -1
    if (id != this.lastCommandId) {
      this.lastCommandId = id
      const name = this.options.command ?? ''
      debugLog(`[pow-amapall][harmony][navi] command=${name}, commandId=${id}, hasNavi=${this.navi != null}`)
      if (name.length > 0) this.command(name, this.options.payload ?? '')
    }
  }
  aboutToDisappear(): void {
    if (this.navi != null && this.listener != null) this.navi.removeAMapNaviListener(this.listener)
    this.navi = null; this.listener = null
  }
  private componentConfig(): IAmapNaviParams {
    return { mType: naviType(this.options.naviType), mNaviType: naviMode(this.options.naviMode), start: componentPoi(this.options.start, 39.909187, 116.397455), end: componentPoi(this.options.end, 39.917839, 116.397029), mRouteStrategy: this.options.strategy ?? 10, goBack: () => this.send('goBack', { status: 'back' }), isNeedCalculateRouteWhenPresent: false }
  }
  build(): void {
    // Native embed dimensions may be absent on nvue; keep the SDK view measurable.
    AMapNaviComponent({ appCustomerConfig: this.componentConfig() })
      .width(this.options.width ?? '100%')
      .height(this.options.height ?? '100%')
  }
}

@Builder
export function buildAmapNavigation(options: AmapNavigationEmbedOptions): void { AmapNavigationNativeView({ options: options }) }

defineNativeEmbed<AmapNavigationEmbedOptions>('pow-amap-navi', {
  builder: buildAmapNavigation,
  nodeRenderType: NodeRenderType.RENDER_TYPE_DISPLAY
})
