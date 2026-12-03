const EARTH_RADIUS = 6371000
const TO_RADIANS = Math.PI / 180

function coordinate(value) {
  const lon = Number(value?.getLng?.() ?? value?.lng ?? value?.[0])
  const lat = Number(value?.getLat?.() ?? value?.lat ?? value?.[1])
  if (!Number.isFinite(lon) || !Number.isFinite(lat) || Math.abs(lon) > 180 || Math.abs(lat) > 90) {
    throw new Error('路线坐标无效')
  }
  return [lon, lat]
}

export function distanceBetween(first, second) {
  const latitudeDelta = (second[1] - first[1]) * TO_RADIANS
  const longitudeDelta = (second[0] - first[0]) * TO_RADIANS
  const a = Math.sin(latitudeDelta / 2) ** 2 +
    Math.cos(first[1] * TO_RADIANS) * Math.cos(second[1] * TO_RADIANS) *
    Math.sin(longitudeDelta / 2) ** 2
  return 2 * EARTH_RADIUS * Math.asin(Math.sqrt(Math.min(1, a)))
}

export function buildNavigationPath(steps) {
  const segments = []
  const stepEnds = []
  const path = []
  let totalDistance = 0
  let previous = null
  steps.forEach((step, stepIndex) => {
    for (const value of step.path || []) {
      const point = coordinate(value)
      if (previous) {
        const length = distanceBetween(previous, point)
        if (length < 0.1) continue
        segments.push({ start: previous, end: point, length, startDistance: totalDistance, stepIndex })
        totalDistance += length
      }
      path.push(point)
      previous = point
    }
    stepEnds.push(totalDistance)
  })
  if (!segments.length) throw new Error('没有可用的导航路线')
  return { segments, stepEnds, path, totalDistance, destination: path[path.length - 1] }
}

// 将实时 GCJ-02 位置投影到真实道路折线上，计算当前路段及剩余距离。
export function matchNavigationPosition(point, geometry, previousProgress = 0) {
  const longitudeScale = EARTH_RADIUS * TO_RADIANS * Math.cos(point[1] * TO_RADIANS)
  const latitudeScale = EARTH_RADIUS * TO_RADIANS
  let best = null
  for (const segment of geometry.segments) {
    const x = (segment.start[0] - point[0]) * longitudeScale
    const y = (segment.start[1] - point[1]) * latitudeScale
    const dx = (segment.end[0] - segment.start[0]) * longitudeScale
    const dy = (segment.end[1] - segment.start[1]) * latitudeScale
    const fraction = Math.max(0, Math.min(1, -(x * dx + y * dy) / (dx * dx + dy * dy)))
    const distance = Math.hypot(x + fraction * dx, y + fraction * dy)
    const progress = segment.startDistance + fraction * segment.length
    const progressChange = Math.abs(progress - previousProgress)
    if (!best || distance < best.distance - 3 ||
        (Math.abs(distance - best.distance) <= 3 && progressChange < best.progressChange)) {
      best = { distance, progress, progressChange, stepIndex: segment.stepIndex }
    }
  }
  return {
    ...best,
    stepDistance: Math.max(0, geometry.stepEnds[best.stepIndex] - best.progress),
    remainingDistance: Math.max(0, geometry.totalDistance - best.progress)
  }
}
