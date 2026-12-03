export function parseNativeResult(value) {
  const result = typeof value === 'string' ? JSON.parse(value) : value
  if (!result || typeof result !== 'object') throw new Error('插件返回数据无效')
  return result
}

export function checkNativeResult(result) {
  const code = Number(result.errCode ?? result.errorCode ?? 0)
  if (code !== 0) throw new Error(result.msg || result.message || `高德请求失败（${code}）`)
  return result
}

export function normalizeNativePoint(value, name = '') {
  if (value == null) return null
  const coordinate = typeof value === 'string' ? value.split(',') : value
  const longitude = coordinate.lon ?? coordinate.lng ?? coordinate.longitude ?? coordinate[0]
  const latitude = coordinate.lat ?? coordinate.latitude ?? coordinate[1]
  if (longitude == null || latitude == null || String(longitude).trim() === '' || String(latitude).trim() === '') return null
  const lon = Number(longitude)
  const lat = Number(latitude)
  if (!Number.isFinite(lon) || !Number.isFinite(lat) || Math.abs(lon) > 180 || Math.abs(lat) > 90) return null
  return {
    lon, lat,
    name: value.name || name,
    address: value.address || '',
    poiId: value.poiId || ''
  }
}

function normalizeRoutePoints(values) {
  const points = typeof values === 'string' ? values.split(';') : values
  if (!Array.isArray(points)) return []
  return points.map(value => normalizeNativePoint(value)).filter(Boolean).map(point => `${point.lon},${point.lat}`)
}

export function normalizeNativeRoutes(result) {
  checkNativeResult(result)
  if (!Array.isArray(result.paths) || !result.paths.length) throw new Error('未找到可用路线，请更换起终点')
  return result.paths.map(path => {
    if (path.pathId == null || String(path.pathId).trim() === '' || !Number.isFinite(Number(path.pathId))) {
      throw new Error('路线缺少有效的导航 ID，请更新插件后重试')
    }
    let points = normalizeRoutePoints(path.points || path.coords || path.polyline)
    if (points.length < 2) {
      points = (path.steps || []).flatMap(step => [
        ...normalizeRoutePoints(step.coords || step.points || step.polyline),
        ...(step.links || []).flatMap(link => normalizeRoutePoints(link.coords || link.points || link.polyline))
      ])
    }
    points = points.filter((point, index) => point !== points[index - 1])
    return {
      pathId: Number(path.pathId),
      distance: Math.max(0, Number(path.distance) || 0),
      duration: Math.max(0, Number(path.duration ?? path.time) || 0),
      trafficLightCount: path.trafficLightCount,
      points
    }
  })
}

export function parseNavigationEvent(event) {
  let detail = event
  for (let depth = 0; depth < 5; depth += 1) {
    detail = parseNativeResult(detail)
    if (detail.event || (detail.type && detail.type !== 'naviCallback')) break
    if (detail.detail == null) break
    detail = detail.detail
  }
  const name = detail.event || detail.type || (detail.status === 'loaded' ? 'naviViewLoaded' : event.type)
  return { ...detail, event: name }
}

export function routeViewport(points, width, height) {
  const coordinates = points.map(point => normalizeNativePoint(point)).filter(Boolean)
  if (!coordinates.length) return null
  let west = coordinates[0].lon
  let east = west
  let south = coordinates[0].lat
  let north = south
  for (const point of coordinates) {
    west = Math.min(west, point.lon)
    east = Math.max(east, point.lon)
    south = Math.min(south, point.lat)
    north = Math.max(north, point.lat)
  }
  const mercator = latitude => Math.log(Math.tan(Math.PI / 4 + Math.max(-85, Math.min(85, latitude)) * Math.PI / 360)) / (2 * Math.PI)
  const longitudeSpan = Math.max((east - west) / 360, 0.000001)
  const latitudeSpan = Math.max(mercator(north) - mercator(south), 0.000001)
  const scale = Math.min(Math.max(100, width - 80) / (256 * longitudeSpan), Math.max(100, height - 80) / (256 * latitudeSpan))
  return { lng: (west + east) / 2, lat: (south + north) / 2, zoomLevel: Math.max(3, Math.min(17, Math.floor(Math.log2(scale)))) }
}

export function formatNativeDistance(value) {
  const meters = Number(value) || 0
  return meters >= 1000 ? `${(meters / 1000).toFixed(1)} 公里` : `${Math.round(meters)} 米`
}

export function formatNativeDuration(value) {
  const minutes = Math.max(0, Math.ceil((Number(value) || 0) / 60))
  return minutes >= 60 ? `${Math.floor(minutes / 60)} 小时 ${minutes % 60} 分钟` : `${minutes} 分钟`
}
