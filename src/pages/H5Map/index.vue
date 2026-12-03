<script setup>
import { computed, nextTick, ref } from 'vue'
import { onReady, onShow, onUnload } from '@dcloudio/uni-app'
import { amapKeys } from '@/config/amap'
import { buildNavigationPath, distanceBetween, matchNavigationPosition } from '@/utils/h5-navigation'
// #ifdef H5
import AMapLoader from '@amap/amap-jsapi-loader'
// #endif

const loading = ref(false)
const ready = ref(false)
const loadError = ref('')
const message = ref('')
const startPoint = ref(null)
const endPoint = ref(null)
const planning = ref(false)
const fields = ref([
  { type: 'start', label: '起点', text: '' },
  { type: 'end', label: '终点', text: '' }
])
const searchTarget = ref('')
const searching = ref(false)
const searchMessage = ref('')
const searchResults = ref([])
const route = ref(null)
const navigating = ref(false)
const rerouting = ref(false)
const navigationStatus = ref('')
const guidance = ref(null)
const pendingRequests = new Set()
let AMap = null
let map = null
let markers = []
let routeLine = null
let searchTimer = null
let searchVersion = 0
let disposed = false
let navigationPath = null
let positionMarker = null
let watchId = null
let signalTimer = null
let navigationSession = 0
let processingPosition = false
let lastPositionAt = 0
let lastConversionAt = 0
let lastProgress = 0
let lastRerouteAt = 0
let offRouteFixes = 0
let arrivalFixes = 0
let lastSpokenStep = -1
let isH5 = false
// #ifdef H5
isH5 = true
// #endif

const canPlan = computed(() => ready.value && startPoint.value && endPoint.value && !planning.value && !navigating.value)
const routeDistance = computed(() => {
  const distance = guidance.value?.remainingDistance ?? route.value?.distance
  return distance == null ? '' : `${(distance / 1000).toFixed(1)} 公里`
})
const routeTime = computed(() => {
  const time = guidance.value?.remainingTime ?? route.value?.time
  return time == null ? '' : `约 ${Math.max(1, Math.ceil(time / 60))} 分钟`
})
const nextTurnDistance = computed(() => {
  if (!guidance.value) return ''
  const distance = guidance.value.stepDistance
  return distance < 1000 ? `前方 ${Math.max(0, Math.round(distance / 10) * 10)} 米` : `前方 ${(distance / 1000).toFixed(1)} 公里`
})

function errorText(error) {
  return error?.message || String(error || '请求失败，请重试')
}

async function initialize() {
  // #ifdef H5
  if (loading.value || ready.value || disposed) return
  if (!amapKeys.web || !amapKeys.webSecurityJsCode) {
    loadError.value = '请在 .env.local 配置高德 Web Key 和安全密钥，然后重启 H5 服务。'
    return
  }
  loading.value = true
  loadError.value = ''
  try {
    window._AMapSecurityConfig = { securityJsCode: amapKeys.webSecurityJsCode }
    AMap = await AMapLoader.load({
      key: amapKeys.web,
      version: '2.0',
      plugins: ['AMap.PlaceSearch', 'AMap.Driving', 'AMap.ToolBar', 'AMap.Scale']
    })
    if (disposed) return
    await nextTick()
    if (disposed) return
    map = new AMap.Map('h5-amap-container', {
      viewMode: '2D', zoom: 11, center: [116.397428, 39.90923], resizeEnable: true
    })
    map.addControl(new AMap.ToolBar())
    map.addControl(new AMap.Scale())
    map.on('click', closeSearch)
    ready.value = true
  } catch (error) {
    if (!disposed) loadError.value = `地图加载失败。${errorText(error)}`
    map?.destroy()
    map = null
    AMapLoader.reset()
  } finally {
    loading.value = false
  }
  // #endif
}

function requestService(execute) {
  return new Promise((resolve, reject) => {
    let settled = false
    const finish = (error, result) => {
      if (settled) return
      settled = true
      clearTimeout(timer)
      pendingRequests.delete(cancel)
      if (error) reject(error)
      else resolve(result)
    }
    const cancel = () => finish(new Error('页面已关闭'))
    const timer = setTimeout(() => finish(new Error('请求超时，请检查网络后重试')), 20000)
    pendingRequests.add(cancel)
    try {
      execute((status, result) => {
        if (status === 'complete') finish(null, result)
        else if (status === 'no_data') finish(new Error('未找到结果，请输入更完整的地点名称'))
        else finish(new Error(result?.message || result?.info || '高德服务请求失败，请重试'))
      })
    } catch (error) {
      finish(error)
    }
  })
}

function clearRoute() {
  route.value = null
  navigationPath = null
  guidance.value = null
  message.value = ''
  if (routeLine && map) map.remove(routeLine)
  routeLine = null
}

function drawMarkers(fitView = true) {
  if (!map || disposed) return
  map.remove(markers)
  markers = [
    { point: startPoint.value, label: '起点' },
    { point: endPoint.value, label: '终点' }
  ].filter(item => item.point).map(item => new AMap.Marker({
    position: [item.point.lon, item.point.lat],
    title: item.point.name,
    label: { content: item.label, direction: 'top' }
  }))
  map.add(markers)
  if (fitView && markers.length) map.setFitView(markers, false, [50, 50, 50, 50], 16)
}

function resetSearch() {
  clearTimeout(searchTimer)
  searchVersion += 1
  searchResults.value = []
  searching.value = false
  searchMessage.value = ''
}

function closeSearch() {
  resetSearch()
  searchTarget.value = ''
}

function onPointInput(field) {
  if (!ready.value || planning.value || navigating.value) return
  resetSearch()
  searchTarget.value = field.type
  // 编辑文本后必须重新选择地点，防止导航继续使用旧坐标。
  if (field.type === 'start') startPoint.value = null
  else endPoint.value = null
  clearRoute()
  drawMarkers()
  if (!field.text.trim()) return
  searching.value = true
  searchTimer = setTimeout(searchPlaces, 350)
}

function onPointFocus(field) {
  if (!ready.value || planning.value || navigating.value) return
  resetSearch()
  searchTarget.value = field.type
  const selected = field.type === 'start' ? startPoint.value : endPoint.value
  if (field.text.trim() && !selected) searchPlaces()
}

async function searchPlaces() {
  clearTimeout(searchTimer)
  const field = fields.value.find(item => item.type === searchTarget.value)
  if (!ready.value || !field?.text.trim() || planning.value || navigating.value) return
  const version = ++searchVersion
  searching.value = true
  searchResults.value = []
  searchMessage.value = ''
  try {
    const search = new AMap.PlaceSearch({ city: '全国', pageSize: 8, extensions: 'base' })
    const result = await requestService(done => search.search(field.text.trim(), done))
    if (disposed || version !== searchVersion) return
    searchResults.value = (result.poiList?.pois || []).filter(poi => poi.location).map(poi => ({
      id: poi.id,
      name: poi.name,
      address: [poi.pname, poi.cityname, poi.adname, poi.address].filter(Boolean).join(' '),
      lon: poi.location.getLng(),
      lat: poi.location.getLat()
    }))
    if (!searchResults.value.length) searchMessage.value = '未找到地点，请输入城市和具体位置。'
  } catch (error) {
    if (!disposed && version === searchVersion) searchMessage.value = errorText(error)
  } finally {
    if (version === searchVersion) searching.value = false
  }
}

function selectPoint(point) {
  if (planning.value || navigating.value || !searchTarget.value) return
  const field = fields.value.find(item => item.type === searchTarget.value)
  clearRoute()
  field.text = point.name
  if (field.type === 'start') startPoint.value = point
  else endPoint.value = point
  closeSearch()
  drawMarkers()
}

async function fetchDrivingRoute(start, end) {
  const driving = new AMap.Driving({ policy: AMap.DrivingPolicy.LEAST_TIME, extensions: 'all' })
  const result = await requestService(done => driving.search([start.lon, start.lat], [end.lon, end.lat], done))
  const selectedRoute = result.routes?.[0]
  if (!selectedRoute?.steps?.length) throw new Error('没有可用的驾车路线，请更换起终点')
  return selectedRoute
}

function renderRoute(selectedRoute, fitView = true) {
  const geometry = buildNavigationPath(selectedRoute.steps)
  if (routeLine) map.remove(routeLine)
  routeLine = new AMap.Polyline({ path: geometry.path, strokeColor: '#2864ed', strokeWeight: 7, strokeOpacity: 0.9, lineJoin: 'round' })
  map.add(routeLine)
  navigationPath = geometry
  route.value = selectedRoute
  if (fitView) map.setFitView([...markers, routeLine], false, [50, 50, 50, 50])
}

async function planRoute() {
  if (!canPlan.value) return
  planning.value = true
  closeSearch()
  clearRoute()
  try {
    const start = startPoint.value
    const end = endPoint.value
    if (start.lon === end.lon && start.lat === end.lat) throw new Error('起点和终点相同，请重新选择')
    const selectedRoute = await fetchDrivingRoute(start, end)
    if (disposed) return
    renderRoute(selectedRoute)
  } catch (error) {
    if (!disposed) message.value = errorText(error)
  } finally {
    planning.value = false
  }
}

function speak(text) {
  // #ifdef H5
  if (!window.speechSynthesis || !window.SpeechSynthesisUtterance) return
  const utterance = new window.SpeechSynthesisUtterance(text)
  utterance.lang = 'zh-CN'
  window.speechSynthesis.cancel()
  window.speechSynthesis.speak(utterance)
  // #endif
}

function stopNavigation(status = '导航已结束') {
  navigationSession += 1
  // #ifdef H5
  if (watchId !== null) navigator.geolocation.clearWatch(watchId)
  if (navigating.value) window.speechSynthesis?.cancel()
  // #endif
  watchId = null
  clearInterval(signalTimer)
  signalTimer = null
  navigating.value = false
  rerouting.value = false
  guidance.value = null
  if (positionMarker && map) map.remove(positionMarker)
  positionMarker = null
  message.value = status
}

function startNavigation() {
  // #ifdef H5
  if (!route.value || !navigationPath || navigating.value || planning.value) return
  if (!window.isSecureContext || !navigator.geolocation) {
    message.value = '实时导航需要通过 HTTPS 或 localhost 访问，并允许浏览器定位。'
    return
  }
  const session = ++navigationSession
  closeSearch()
  message.value = ''
  navigating.value = true
  guidance.value = null
  navigationStatus.value = '正在获取当前位置…'
  processingPosition = false
  lastPositionAt = Date.now()
  lastConversionAt = 0
  lastProgress = 0
  lastRerouteAt = 0
  offRouteFixes = 0
  arrivalFixes = 0
  lastSpokenStep = -1
  try {
    speak('导航已开始，正在获取当前位置')
    watchId = navigator.geolocation.watchPosition(
      position => updatePosition(position, session),
      error => {
        if (session !== navigationSession || disposed) return
        if (error.code === 1) {
          stopNavigation('定位权限被拒绝，请允许浏览器访问位置后重试。')
        } else {
          guidance.value = null
          navigationStatus.value = '定位信号暂不可用，正在重新定位…'
        }
      },
      { enableHighAccuracy: true, maximumAge: 1000, timeout: 15000 }
    )
    signalTimer = setInterval(() => {
      if (Date.now() - lastPositionAt > 15000) {
        guidance.value = null
        navigationStatus.value = '定位信号暂不可用，正在重新定位…'
      }
    }, 4000)
    uni.pageScrollTo({ scrollTop: 0, duration: 200 })
  } catch (error) {
    stopNavigation(`导航启动失败。${errorText(error)}`)
  }
  // #endif
}

async function rerouteFrom(point, session) {
  if (rerouting.value || Date.now() - lastRerouteAt < 15000) return
  lastRerouteAt = Date.now()
  rerouting.value = true
  guidance.value = null
  navigationStatus.value = '正在根据当前位置重新规划路线…'
  speak('正在重新规划路线')
  try {
    const selectedRoute = await fetchDrivingRoute(point, endPoint.value)
    if (disposed || session !== navigationSession) return
    startPoint.value = { ...point, name: '当前位置', address: '' }
    fields.value[0].text = '当前位置'
    drawMarkers(false)
    renderRoute(selectedRoute, false)
    lastProgress = 0
    offRouteFixes = 0
    arrivalFixes = 0
    lastSpokenStep = -1
    applyGuidance(matchNavigationPosition([point.lon, point.lat], navigationPath))
  } catch (error) {
    if (!disposed && session === navigationSession) navigationStatus.value = `重新规划失败，稍后重试。${errorText(error)}`
  } finally {
    if (session === navigationSession) rerouting.value = false
  }
}

function applyGuidance(match) {
  const step = route.value.steps[match.stepIndex]
  guidance.value = {
    ...match,
    instruction: step.instruction || '沿当前道路行驶',
    remainingTime: route.value.time * match.remainingDistance / navigationPath.totalDistance
  }
  navigationStatus.value = '实时导航中'
  if (lastSpokenStep !== match.stepIndex) {
    lastSpokenStep = match.stepIndex
    speak(guidance.value.instruction)
  }
}

async function updatePosition(position, session) {
  if (disposed || session !== navigationSession || processingPosition || Date.now() - lastConversionAt < 1500) return
  const { longitude, latitude, accuracy } = position.coords
  if (!Number.isFinite(longitude) || !Number.isFinite(latitude) || !Number.isFinite(accuracy) ||
      accuracy > 80 || Date.now() - position.timestamp > 15000) {
    guidance.value = null
    navigationStatus.value = '定位精度不足，正在获取更准确的位置…'
    return
  }
  processingPosition = true
  lastConversionAt = Date.now()
  try {
    // 浏览器 GPS 坐标转换为高德 GCJ-02，再与规划道路匹配。
    const converted = await requestService(done => AMap.convertFrom([longitude, latitude], 'gps', done))
    if (disposed || session !== navigationSession) return
    const location = converted.locations?.[0]
    if (!location) throw new Error('定位坐标转换失败')
    const point = { lon: location.getLng(), lat: location.getLat() }
    lastPositionAt = Date.now()
    if (!positionMarker) {
      positionMarker = new AMap.CircleMarker({
        center: [point.lon, point.lat], radius: 8, strokeColor: '#ffffff',
        strokeWeight: 3, fillColor: '#1677ff', fillOpacity: 1, zIndex: 200
      })
      map.add(positionMarker)
    } else {
      positionMarker.setCenter([point.lon, point.lat])
    }
    map.setZoomAndCenter(17, [point.lon, point.lat])
    if (rerouting.value) return
    const match = matchNavigationPosition([point.lon, point.lat], navigationPath, lastProgress)
    const offRoute = match.distance > Math.max(60, accuracy * 1.5)
    offRouteFixes = offRoute ? offRouteFixes + 1 : 0
    if (offRoute) {
      guidance.value = null
      navigationStatus.value = '当前位置偏离规划路线，正在确认位置…'
      if (lastSpokenStep === -1 || offRouteFixes >= 3) void rerouteFrom(point, session)
      return
    }
    lastProgress = match.progress
    applyGuidance(match)
    const nearDestination = match.remainingDistance < 50 && accuracy <= 40 &&
      distanceBetween([point.lon, point.lat], navigationPath.destination) < 35
    arrivalFixes = nearDestination ? arrivalFixes + 1 : 0
    if (arrivalFixes >= 2) {
      stopNavigation('已到达目的地附近，导航结束。')
      speak('已到达目的地附近，导航结束')
      return
    }
  } catch (error) {
    if (!disposed && session === navigationSession) {
      guidance.value = null
      navigationStatus.value = `位置更新失败，正在重试。${errorText(error)}`
    }
  } finally {
    if (session === navigationSession) processingPosition = false
  }
}

onReady(initialize)
onShow(async () => {
  await nextTick()
  map?.resize()
})
onUnload(() => {
  stopNavigation('')
  disposed = true
  resetSearch()
  pendingRequests.forEach(cancel => cancel())
  map?.destroy()
  map = null
  markers = []
  routeLine = null
})
</script>

<template>
  <view class="h5-map-page" @click="closeSearch">
    <view v-if="!isH5" class="card">
      <text class="muted">请在浏览器中打开此页面。</text>
    </view>
    <!-- #ifdef H5 -->
    <view v-if="!navigating" class="card route-form">
      <view v-for="field in fields" :key="field.type" class="location-field" :class="{ active: searchTarget === field.type }" @click.stop>
        <text class="field-label" :class="field.type">{{ field.label }}</text>
        <view class="field-content">
          <input v-model="field.text" class="location-input" :aria-label="field.label" :placeholder="`请输入${field.label}，从下拉列表选择`" :disabled="!ready || planning" confirm-type="search" @input="onPointInput(field)" @focus="onPointFocus(field)" @confirm="searchPlaces" />
          <text v-if="field.type === 'start' && startPoint" class="selected-address">{{ startPoint.address }}</text>
          <text v-if="field.type === 'end' && endPoint" class="selected-address">{{ endPoint.address }}</text>
        </view>
        <view v-if="searchTarget === field.type && (searching || searchMessage || searchResults.length)" class="suggestions" role="listbox">
          <text v-if="searching" class="search-state">正在搜索…</text>
          <text v-else-if="searchMessage" class="search-state">{{ searchMessage }}</text>
          <view v-for="(point, index) in searchResults" :key="point.id || index" class="suggestion" role="option" @click="selectPoint(point)">
            <text class="place-name">{{ point.name }}</text>
            <text class="place-address">{{ point.address }}</text>
          </view>
        </view>
      </view>
      <button class="primary" :disabled="!canPlan" :loading="planning" @click="planRoute">规划路线</button>
      <text v-if="message" class="status" role="status">{{ message }}</text>
    </view>
    <view v-if="navigating" class="card navigation-card">
      <text class="navigation-status" role="status">{{ navigationStatus }}</text>
      <text v-if="guidance" class="turn-distance">{{ nextTurnDistance }}</text>
      <text v-if="guidance" class="turn-instruction">{{ guidance.instruction }}</text>
      <view v-if="guidance" class="route-metrics navigation-metrics">
        <text>剩余 {{ routeDistance }}</text>
        <text>{{ routeTime }}</text>
      </view>
      <button class="stop-navigation" @click="stopNavigation()">结束导航</button>
    </view>
    <view class="map-frame">
      <view id="h5-amap-container" class="map-canvas" />
      <view v-if="!ready" class="map-state">
        <text>{{ loading ? '正在加载地图…' : '地图尚未就绪' }}</text>
        <text v-if="loadError" class="status">{{ loadError }}</text>
        <button v-if="loadError" class="retry" @click="initialize">重新加载</button>
      </view>
    </view>
    <view v-if="route && !navigating" class="card route-summary">
      <view class="route-metrics">
        <text class="distance">{{ routeDistance }}</text>
        <text class="duration">{{ routeTime }}</text>
      </view>
      <button class="primary" @click="startNavigation">确认导航</button>
      <text class="navigation-hint">导航使用实时位置，请允许浏览器定位并保持页面在前台。</text>
    </view>
    <!-- #endif -->
  </view>
</template>

<style scoped>
.h5-map-page { padding: 24rpx; padding-bottom: calc(24rpx + env(safe-area-inset-bottom)); }
.card { padding: 28rpx; margin-bottom: 24rpx; }
.route-form { position: relative; z-index: 2; }
.location-field { position: relative; display: flex; align-items: flex-start; gap: 20rpx; padding: 20rpx 0; }
.location-field.active { z-index: 3; }
.field-label { flex-shrink: 0; line-height: 80rpx; font-size: 26rpx; font-weight: 600; }
.start { color: #16875b; }
.end { color: #d45d3b; }
.field-content { flex: 1; min-width: 0; }
.location-input { height: 80rpx; padding: 0 20rpx; background: #f4f6fa; border-radius: 14rpx; font-size: 28rpx; }
.selected-address { display: block; color: #748198; font-size: 23rpx; line-height: 1.7; margin-top: 10rpx; }
.suggestions { position: absolute; top: 100%; left: 0; right: 0; max-height: 280px; overflow-y: auto; background: #fff; border: 1px solid #e2e7f0; border-radius: 14rpx; box-shadow: 0 12rpx 36rpx #16243b20; }
.suggestion { padding: 24rpx; cursor: pointer; border-bottom: 1px solid #edf0f5; }
.suggestion:last-child { border-bottom: 0; }
.suggestion:hover { background: #f4f7ff; }
.place-name { display: block; font-size: 28rpx; font-weight: 600; line-height: 1.5; }
.place-address { display: block; color: #748198; font-size: 23rpx; line-height: 1.6; margin-top: 8rpx; }
.search-state { display: block; padding: 24rpx; color: #748198; font-size: 26rpx; line-height: 1.7; }
.primary { margin-top: 20rpx; }
.map-frame { position: relative; z-index: 1; height: 48vh; min-height: 280px; border-radius: 24rpx; overflow: hidden; background: #e6ecf4; margin-bottom: 24rpx; }
.map-canvas { width: 100%; height: 100%; }
.map-state { position: absolute; inset: 0; display: flex; flex-direction: column; align-items: center; justify-content: center; padding: 28rpx; background: #edf2f8; text-align: center; }
.status { display: block; margin-top: 20rpx; color: #66758c; line-height: 1.7; font-size: 26rpx; overflow-wrap: anywhere; }
.retry { margin-top: 24rpx; color: #2864ed; font-size: 26rpx; }
.route-metrics { display: flex; align-items: baseline; gap: 24rpx; }
.distance { font-size: 38rpx; font-weight: 700; }
.duration { color: #748198; font-size: 28rpx; }
.navigation-card { background: #173b71; color: #fff; }
.navigation-status { display: block; color: #d3e3ff; font-size: 25rpx; line-height: 1.7; }
.turn-distance { display: block; margin-top: 20rpx; font-size: 48rpx; font-weight: 700; }
.turn-instruction { display: block; margin-top: 18rpx; font-size: 32rpx; line-height: 1.7; }
.navigation-metrics { margin-top: 24rpx; color: #d3e3ff; font-size: 26rpx; }
.stop-navigation { margin-top: 28rpx; border-radius: 16rpx; font-size: 28rpx; background: #fff; color: #173b71; }
.navigation-hint { display: block; margin-top: 20rpx; color: #748198; font-size: 24rpx; line-height: 1.7; }
button[disabled] { opacity: 0.5; }
</style>
