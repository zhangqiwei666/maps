<script setup>
import { computed, nextTick, ref, watch } from 'vue'
import { onHide, onShow, onUnload } from '@dcloudio/uni-app'
import { amapKeys } from '@/config/amap'

// #ifdef APP-PLUS
import {
  amapPrivacyDidShow,
  amapUserDidAgreePrivacy,
  setAmapKey,
  checkAndRequestLocationPermission,
  getAmapLocation,
  searchAmapPoisWithKeywords,
  startAmapNavi
} from '@/uni_modules/pow-amapall'
// #endif

const ready = ref(false)
const map = ref(null)
const startPoint = ref(null)
const endPoint = ref(null)
const useCurrentStart = ref(true)
const locating = ref(false)
const searchTarget = ref('')
const keyword = ref('')
const city = ref('')
const results = ref([])
const searching = ref(false)
const searchMessage = ref('')
const navigationMessage = ref('')
const pendingRequests = new Set()
let searchVersion = 0
let disposed = false
let lastNavigationAt = 0
let nativeApp = false
// #ifdef APP-PLUS
nativeApp = true
// #endif

const startLabel = computed(() => {
  if (useCurrentStart.value) return '我的位置'
  return startPoint.value?.name || '选择起点'
})
const canNavigate = computed(() => ready.value && endPoint.value &&
  (useCurrentStart.value || startPoint.value) && !locating.value)

function showError(error) {
  if (disposed) return
  uni.showToast({ title: error?.message || '调用失败，请检查网络与插件配置', icon: 'none' })
}

// SDK 回调可能返回对象或 JSON 字符串，统一处理超时和页面退出。
function requestPlugin(execute) {
  return new Promise((resolve, reject) => {
    let settled = false
    const finish = (error, value) => {
      if (settled) return
      settled = true
      clearTimeout(timer)
      pendingRequests.delete(cancel)
      if (error) reject(error)
      else resolve(value)
    }
    const cancel = () => finish(new Error('页面已关闭'))
    const timer = setTimeout(() => finish(new Error('请求超时，请检查网络和定位权限后重试')), 20000)
    pendingRequests.add(cancel)
    try {
      execute(value => {
        try {
          const result = typeof value === 'string' ? JSON.parse(value) : value
          if (!result || typeof result !== 'object') throw new Error('高德返回的数据无效')
          finish(null, result)
        } catch (error) {
          finish(error)
        }
      })
    } catch (error) {
      finish(error)
    }
  })
}

function checkResult(result) {
  const errorCode = result.errCode ?? result.errorCode ?? 0
  if (Number(errorCode) !== 0) {
    throw new Error(result.msg || result.errorInfo || `高德请求失败（${errorCode}）`)
  }
}

function toPoint(value, fallbackName = '') {
  const lonValue = value.lon ?? value.lng
  const latValue = value.lat
  if (lonValue == null || latValue == null || lonValue === '' || latValue === '') return null
  const lon = Number(lonValue)
  const lat = Number(latValue)
  if (!Number.isFinite(lon) || !Number.isFinite(lat) ||
      lon < -180 || lon > 180 || lat < -90 || lat > 90) return null
  return {
    lon,
    lat,
    name: value.name || fallbackName,
    address: value.address || '',
    poiId: value.poiId || ''
  }
}

function enableMap() {
  // #ifdef APP-PLUS
  const platform = uni.getSystemInfoSync().platform
  const key = platform === 'android' ? amapKeys.android : amapKeys.ios
  if (!key) {
    showError(new Error('请先配置对应平台的高德 Key'))
    return
  }
  uni.showModal({
    title: '使用高德地图',
    content: '地图、地点搜索和导航由高德 SDK 提供。使用当前位置及实时导航需要访问位置信息。是否同意启用？',
    confirmText: '同意启用',
    cancelText: '暂不启用',
    success(result) {
      if (!result.confirm || disposed) return
      try {
        amapPrivacyDidShow()
        amapUserDidAgreePrivacy()
        setAmapKey(amapKeys.ios, amapKeys.android)
        ready.value = true
      } catch (error) {
        showError(error)
      }
    }
  })
  // #endif
}

async function locateStart() {
  if (!ready.value || locating.value) return null
  closeSearch()
  locating.value = true
  // #ifdef APP-PLUS
  try {
    const permission = await requestPlugin(done => checkAndRequestLocationPermission(done))
    if (disposed) return null
    checkResult(permission)
    const result = await requestPlugin(done => getAmapLocation({ needAddress: true, accuracy: 5 }, done))
    if (disposed) return null
    checkResult(result)
    const point = toPoint(result, '我的位置')
    if (!point) throw new Error('未获取到有效位置，请开启手机定位并重试')
    startPoint.value = point
    useCurrentStart.value = true
    navigationMessage.value = ''
    if (!city.value.trim() && result.city) city.value = result.city
    return point
  } catch (error) {
    showError(error)
  } finally {
    locating.value = false
  }
  // #endif
  return null
}

function resetSearch() {
  searchVersion += 1
  results.value = []
  searching.value = false
  searchMessage.value = ''
}

async function openSearch(target) {
  if (locating.value) return
  resetSearch()
  searchTarget.value = target
  keyword.value = ''
  await nextTick()
  uni.pageScrollTo({ selector: '.search-card', duration: 200 })
}

function closeSearch() {
  resetSearch()
  searchTarget.value = ''
}

async function searchPlaces() {
  const query = keyword.value.trim()
  if (!query || !searchTarget.value || searching.value) return
  const version = ++searchVersion
  searching.value = true
  results.value = []
  searchMessage.value = ''
  // #ifdef APP-PLUS
  try {
    const result = await requestPlugin(done => searchAmapPoisWithKeywords(query, city.value.trim(), done))
    if (disposed || version !== searchVersion) return
    checkResult(result)
    if (!Array.isArray(result.pois)) throw new Error('地点搜索返回异常，请重试')
    results.value = result.pois.map(poi => toPoint(poi)).filter(Boolean)
    if (!results.value.length) searchMessage.value = '未找到地点，请修改关键词或城市后重试。'
  } catch (error) {
    if (!disposed && version === searchVersion) searchMessage.value = error.message || '地点搜索失败，请重试。'
  } finally {
    if (version === searchVersion) searching.value = false
  }
  // #endif
}

async function selectPlace(point) {
  if (locating.value) return
  if (searchTarget.value === 'start') {
    startPoint.value = point
    useCurrentStart.value = false
  } else {
    endPoint.value = point
  }
  navigationMessage.value = ''
  closeSearch()
  await nextTick()
  uni.pageScrollTo({ selector: '.route-card', duration: 200 })
}

function swapPoints() {
  if (!startPoint.value || !endPoint.value || locating.value) return
  const previousStart = startPoint.value
  startPoint.value = endPoint.value
  endPoint.value = previousStart
  useCurrentStart.value = false
  navigationMessage.value = ''
}

async function navigate() {
  if (!canNavigate.value || Date.now() - lastNavigationAt < 1500) return
  lastNavigationAt = Date.now()
  navigationMessage.value = ''
  // 使用当前位置时每次重新定位，避免按旧坐标规划路线。
  const start = useCurrentStart.value ? await locateStart() : startPoint.value
  const end = endPoint.value
  if (disposed || !start || !end) return
  if (start.lon === end.lon && start.lat === end.lat) {
    showError(new Error('起点和终点相同，请重新选择'))
    return
  }
  // #ifdef APP-PLUS
  try {
    navigationMessage.value = '正在打开高德路线规划，请在规划页选择路线并开始导航。'
    startAmapNavi({
      start: { lon: start.lon, lat: start.lat, name: start.name, poiId: start.poiId },
      end: { lon: end.lon, lat: end.lat, name: end.name, poiId: end.poiId },
      naviType: 'drive',
      startNaviDirectly: false,
      useGaodeTts: true,
      broadcastType: 0
    }, value => {
      if (disposed) return
      try {
        const result = typeof value === 'string' ? JSON.parse(value) : value
        if (result) checkResult(result)
      } catch (error) {
        navigationMessage.value = error.message || '路线规划失败，请重试'
        showError(error)
      }
    })
  } catch (error) {
    navigationMessage.value = error.message || '导航启动失败，请重试'
    showError(error)
  }
  // #endif
}

async function syncMapLifecycle(method) {
  await nextTick()
  map.value?.[method]?.()
}

async function refreshMarkers() {
  await nextTick()
  const controller = map.value
  if (!controller || disposed) return
  const markers = [
    { point: startPoint.value, id: 'route-start', label: '起点' },
    { point: endPoint.value, id: 'route-end', label: '终点' }
  ].filter(item => item.point).map(item => ({
    id: item.id,
    lng: item.point.lon,
    lat: item.point.lat,
    title: item.label,
    callout: { content: `${item.label} · ${item.point.name}`, textColor: '#16243b', fontSize: 13 }
  }))
  try {
    controller.removeAllMarkers()
    if (!markers.length) return
    controller.addMarkers(JSON.stringify(markers))
    if (markers.length === 1) {
      controller.moveTo(JSON.stringify({ lng: markers[0].lng, lat: markers[0].lat }))
      return
    }
    controller.setVisibleIncludeMarkers(JSON.stringify({
      markers: markers.map(item => ({ id: item.id })),
      paddingTop: 60, paddingBottom: 80, paddingLeft: 40, paddingRight: 40, animated: true
    }))
  } catch (error) {
    showError(error)
  }
}

watch([startPoint, endPoint], refreshMarkers)
watch(map, () => {
  syncMapLifecycle('notifyHostPageShow')
  refreshMarkers()
})
onShow(() => syncMapLifecycle('notifyHostPageShow'))
onHide(() => syncMapLifecycle('notifyHostPageHide'))
onUnload(() => {
  disposed = true
  searchVersion += 1
  map.value?.notifyHostPageHide?.()
  pendingRequests.forEach(cancel => cancel())
})
</script>

<template>
  <view class="page">
    <view v-if="!nativeApp" class="card">
      <text class="title">高德起终点导航</text>
      <text class="muted">请使用 Android 自定义基座或 APK 体验地点搜索、路线规划和实时语音导航。</text>
    </view>
    <view v-else-if="!ready" class="card">
      <text class="title">高德起终点导航</text>
      <text class="muted">选择出发地和目的地，规划驾车路线并开启语音导航。</text>
      <button class="primary" @click="enableMap">启用地图</button>
    </view>

    <!-- #ifdef APP-PLUS -->
    <view v-if="ready">
      <view class="map-container">
        <pow-amapall ref="map" class="amap" initlocation="116.397428,39.90923,12" />
      </view>
      <view class="card route-card">
        <text class="title">驾车路线</text>
        <view class="point-row" @click="openSearch('start')">
          <text class="point-label start-label">起点</text>
          <view class="point-info">
            <text class="point-name">{{ startLabel }}</text>
            <text class="muted point-address">{{ startPoint?.address || '点击搜索出发地' }}</text>
          </view>
          <text class="change">更改</text>
        </view>
        <button class="secondary" :loading="locating" :disabled="locating" @click="locateStart">使用当前位置作为起点</button>
        <view class="point-row end-row" @click="openSearch('end')">
          <text class="point-label end-label">终点</text>
          <view class="point-info">
            <text class="point-name">{{ endPoint?.name || '选择终点' }}</text>
            <text class="muted point-address">{{ endPoint?.address || '点击搜索目的地' }}</text>
          </view>
          <text class="change">更改</text>
        </view>
        <button class="secondary" :disabled="!startPoint || !endPoint || locating" @click="swapPoints">交换起终点</button>
        <button class="primary" :disabled="!canNavigate" :loading="locating" @click="navigate">规划路线并导航</button>
        <text v-if="navigationMessage" class="status" aria-live="polite">{{ navigationMessage }}</text>
      </view>
      <view v-if="searchTarget" class="card search-card">
        <view class="search-header">
          <text class="search-title">{{ searchTarget === 'start' ? '搜索起点' : '搜索终点' }}</text>
          <text class="change" @click="closeSearch">关闭</text>
        </view>
        <input v-model="city" class="input city-input" placeholder="城市（可选，留空搜索全国）" @input="resetSearch" />
        <input v-model="keyword" class="input" placeholder="输入地点名称，例如火车站、医院" confirm-type="search" @input="resetSearch" @confirm="searchPlaces" />
        <button class="primary" :loading="searching" :disabled="searching || !keyword.trim()" @click="searchPlaces">搜索地点</button>
        <text v-if="searchMessage" class="status">{{ searchMessage }}</text>
        <view v-for="(point, index) in results" :key="point.poiId || index" class="search-result" @click="selectPlace(point)">
          <text class="point-name">{{ point.name }}</text>
          <text class="muted point-address">{{ point.address || '地址信息暂缺' }}</text>
        </view>
      </view>
    </view>
    <!-- #endif -->
  </view>
</template>

<style scoped>
.map-container { height: 500rpx; margin-bottom: 28rpx; }
.amap { width: 100%; height: 500rpx; }
.point-row { display: flex; gap: 20rpx; align-items: center; padding: 20rpx 0; }
.point-label { flex-shrink: 0; font-size: 24rpx; font-weight: 700; }
.start-label { color: #16875b; }
.end-label { color: #d45d3b; }
.point-info { flex: 1; min-width: 0; }
.point-name { display: block; font-size: 30rpx; font-weight: 600; line-height: 1.5; }
.point-address { display: block; margin-top: 6rpx; font-size: 24rpx; }
.change { color: #2864ed; font-size: 26rpx; padding: 16rpx 0 16rpx 16rpx; flex-shrink: 0; }
.end-row { margin-top: 20rpx; border-top: 1rpx solid #edf0f5; }
.secondary { margin-top: 16rpx; background: #edf2ff; color: #2864ed; border-radius: 18rpx; font-size: 26rpx; }
.input { height: 96rpx; padding: 0 24rpx; background: #f4f6fa; border-radius: 16rpx; font-size: 28rpx; }
.city-input { margin-bottom: 20rpx; }
.search-header { display: flex; justify-content: space-between; align-items: center; margin-bottom: 24rpx; }
.search-title { font-size: 32rpx; font-weight: 700; }
.search-result { padding: 28rpx 0; border-bottom: 1rpx solid #edf0f5; }
.status { display: block; margin-top: 24rpx; color: #748198; line-height: 1.7; font-size: 26rpx; }
button[disabled] { opacity: 0.55; }
</style>
