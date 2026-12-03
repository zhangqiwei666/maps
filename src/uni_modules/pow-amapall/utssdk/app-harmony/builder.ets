import {
  AMap,
  CameraUpdateFactory,
  LatLng,
  MapView,
  MapViewComponent,
  MapViewManager
} from '@amap/amap_lbs_map3d'

import {
  AMapNaviComponent,
  AMapNaviFactory,
  AmapNaviType,
  NaviType,
  INaviPoi,
  INaviLatLng,
  IAMapNavi
} from '@amap/amap_lbs_navi'

interface MapOptions {
  center: string
  zoomLevel: number
  onMapLoaded: () => void
  onMapRendered: () => void
  mapController: AMap | null
  mapView: MapView | null
  sdkKey: string
  mapViewName: string
}

@Builder
export function buildMap(params: ESObject) {
  Column() {
    MapViewComponent({ mapViewName: params.mapViewName as string })
      .width('100%')
      .height('100%')
  }
  .width('100%')
  .height('100%')
}

// ==================== 导航视图构建 ====================

interface NaviOptions {
  sdkKey: string
  naviViewName: string
  startLat: number
  startLng: number
  endLat: number
  endLng: number
  naviType: string  // drive, walk, ride, truck
  naviMode: string  // gps, emulator
  onNaviCallback: (event: string, data: ESObject) => void
  goBack: () => void
}

// 辅助函数：获取导航类型
function getNaviType(naviType: string): AmapNaviType {
  if (naviType === 'walk') {
    return AmapNaviType.Walk
  } else if (naviType === 'ride') {
    return AmapNaviType.Ride
  }
  // 默认返回驾车类型（货车在鸿蒙 SDK 中可能也使用 Driver 类型）
  return AmapNaviType.Driver
}

// 辅助函数：获取导航模式
function getNaviMode(naviMode: string): NaviType {
  if (naviMode === 'gps') {
    return NaviType.GPS
  }
  return NaviType.EMULATOR
}

// 辅助函数：构建起点坐标
function getStartLatLng(params: ESObject): INaviLatLng {
  return {
    latitude: params.startLat || 39.909187,
    longitude: params.startLng || 116.397455
  }
}

// 辅助函数：构建终点坐标
function getEndLatLng(params: ESObject): INaviLatLng {
  return {
    latitude: params.endLat || 39.917839,
    longitude: params.endLng || 116.397029
  }
}

@Builder
export function buildNavi(params: ESObject) {
  AMapNaviComponent({
    appCustomerConfig: {
      mType: getNaviType(params.naviType || 'drive'),
      mNaviType: getNaviMode(params.naviMode || 'emulator'),
      start: {
        coordinate: getStartLatLng(params)
      },
      end: {
        coordinate: getEndLatLng(params)
      },
      mRouteStrategy: 10,
      goBack: () => {
        if (params.goBack) {
          params.goBack()
        }
      },
      isNeedCalculateRouteWhenPresent: true
    }
  })
  .width('100%')
  .height('100%')
}
