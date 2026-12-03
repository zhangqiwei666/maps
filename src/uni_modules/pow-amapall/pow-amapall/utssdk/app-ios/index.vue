<template>
	<view class="defaultStyles">
	</view>
</template>
<script lang="uts">
	import {
		UIButton,
		UIControl
		, UIEdgeInsets

	} from "UIKit"

	import {
		MAMapView
	} from 'AMapNaviKit'

	import { NSData } from 'Foundation'
	import { pluginLog } from '../interface.uts'

	import { CGFloat } from 'CoreFoundation';
	import { Int } from 'Swift';

	function parsePolylineLineCapType(lineCapType : string | null) : MALineCapType | null {
		if (lineCapType == null) {
			return null
		}
		switch (lineCapType) {
			case 'LineCapButt':
				return kMALineCapButt
			case 'LineCapRound':
				return kMALineCapRound
			case 'LineCapSquare':
				return kMALineCapSquare
			case 'LineCapArrow':
				return kMALineCapArrow
			default:
				pluginLog(`不支持的lineCapType:${lineCapType}`)
				return null
		}
	}

	function parsePolylineLineJoinType(lineJoinType : string | null) : MALineJoinType | null {
		if (lineJoinType == null) {
			return null
		}
		switch (lineJoinType) {
			case 'LineJoinBevel':
				return kMALineJoinBevel
			case 'LineJoinMiter':
				return kMALineJoinMiter
			case 'LineJoinRound':
				return kMALineJoinRound
			default:
				pluginLog(`不支持的lineJoinType:${lineJoinType}`)
				return null
		}
	}

	function getPolylineStrokeColors(lineObj : UTSJSONObject) : Array<UIColor> | null {
		let pointsAny = lineObj.getArray('points')
		let colorListAny = lineObj.getArray('colorList')
		if (pointsAny == null || colorListAny == null) {
			return null
		}
		let points = pointsAny as Array<string>
		let colorList = colorListAny as Array<string>
		if (points == null || points.length < 2 || colorList == null || colorList.length == 0) {
			return null
		}
		let segmentCount = points.length - 1
		let strokeColors = new Array<UIColor>()
		for (let i = 0; i < segmentCount; i++) {
			if (i >= colorList.length) {
				strokeColors.append(parseColorForOverlay(colorList[colorList.length - 1]))
			} else {
				strokeColors.append(parseColorForOverlay(colorList[i]))
			}
		}
		return strokeColors
	}

	function getMassPointAnchor(anchor : string | null) : CGPoint {
		if (anchor == 'bottomCenter') {
			return CGPoint(x = CGFloat(0.5), y = CGFloat(1.0))
		}
		return CGPoint(x = CGFloat(0.5), y = CGFloat(0.5))
	}

	//原生提供以下属性或方法的实现
	export default {
		/**
		 * 组件名称，也就是开发者使用的标签
		 */
		name: "pow-amapall",
		/**
		 * 组件涉及的事件声明，只有声明过的事件，才能被正常发送
		 */
		emits: ['markerClick', 'massPointClick', 'overlayClick', 'regionWillChange', 'regionDidChange', 'mapLoaded', 'mapClick', 'mapScreenshotRes', 'markerDrag', 'screenPointByLngLatRes', 'latLngByscreenPointRes'],
		/**
		 * 属性声明，组件的使用者会传递这些属性值到组件
		 */
		props: {
			"initlocation": {
				type: String,
				default: ""
			},
			"useTianditu": {
				type: Boolean,
				default: false
			},
			"useTiandituZhuji": {
				type: Boolean,
				default: false
			},
			"useTiandituYingxiang": {
				type: Boolean,
				default: false
			},
			"keyTianditu": {
				type: String,
				default: ""
			}
		},
		/**
		 * 组件内部变量声明
		 */
		data() {
			return {
				heatMapOverlay: null as MAHeatMapTileOverlay | null,
				amapViewDelegate: null as PowAMapViewDelegate | null,
				tileOverlayCache: [] as Array<Map<string, any>>,
				moveAnimationController: null as PowAmapAllMoveAnimationController | null,
				tiandituController: null as PowTiandituController | null,
				myLocationMarkerEnabled: false,
				myLocationMarkerVisible: false,
				myLocationMarkerParams: ''
			}
		},

		/**
		 * 属性变化监听器实现
		 */
		watch: {
			"initlocation": {
				handler(newValue : string, oldValue : string) {
					this.applyInitLocation(newValue)
				},
				immediate: true
			},
			"useTianditu": {
				handler(newValue : boolean, oldValue : boolean) {
					this.updateTiandituOverlay()
				},
				immediate: false
			},
			"useTiandituZhuji": {
				handler(newValue : boolean, oldValue : boolean) {
					this.updateTiandituOverlay()
				},
				immediate: false
			},
			"useTiandituYingxiang": {
				handler(newValue : boolean, oldValue : boolean) {
					this.updateTiandituOverlay()
				},
				immediate: false
			},
			"keyTianditu": {
				handler(newValue : string, oldValue : string) {
					this.updateTiandituOverlay()
				},
				immediate: false
			}
		},
		/**
		 * 规则：如果没有配置expose，则methods中的方法均对外暴露，如果配置了expose，则以expose的配置为准向外暴露
		 * ['publicMethod'] 含义为：只有 `publicMethod` 在实例上可用
		 */
	        expose: ['notifyHostPageShow', 'notifyHostPageHide', 'changeCameraDegree', 'showHeatMap','removeHeatMap', 'showMyLocation', 'showTraffic', 'showMapPoi', 'showMyLocationBtn', 'showCompassBtn', 'showZoomBtn', 'enableZoomGesture', 'enableScrollGesture', 'enableTiltGesture', 'enableRotateGesture', 'showScaleSize', 'getCameraInfo', 'moveTo', 'zoomTo', 'addMarkers', 'removeSomeMarkers', 'setMinAndZoomLevel', 'removeAllMarkers', 'moveMarkerPosition', 'changeMarker', 'changeMarkerRotate', 'updateMarkerCalloutContent', 'drawPolyline', 'updatePolylinePoints', 'removePolyline', 'removeAllPolylines', 'drawCircle', 'removeCircle', 'removeAllCircles', 'drawPolygon', 'updatePolygonPoints', 'removePolygon', 'removeAllPolygons', 'setVisibleIncludeMarkers', 'setMapType', 'setCustomMapStyle', 'addMoveAnimation', 'changeLanguage', 'mapScreenshot', 'setMyLocationIcon', 'getScreenPointByLngLat', 'getLngLatByScreenPoint', 'addMassPoints', 'updateMassPoints', 'removeSomeMassPoints', 'removeAllMassPoints', 'addUrlTileOverlay', 'removeUrlTileOverlay'],
		methods: {
			applyMarkerInfoPatch(markerInfo : UTSJSONObject, patchObj : UTSJSONObject) {
				let title = patchObj.getString('title')
				if (title != null) {
					markerInfo.set('title', title)
				}
				let subtitle = patchObj.getString('subtitle')
				if (subtitle != null) {
					markerInfo.set('subtitle', subtitle)
				}
				let lat = patchObj.getNumber('lat')
				if (lat != null) {
					markerInfo.set('lat', lat)
				}
				let lng = patchObj.getNumber('lng')
				if (lng != null) {
					markerInfo.set('lng', lng)
				}
				let rotate = patchObj.getNumber('rotate')
				if (rotate != null) {
					markerInfo.set('rotate', rotate)
				}
				let zIndex = patchObj.getNumber('zIndex')
				if (zIndex != null) {
					markerInfo.set('zIndex', zIndex)
				}
				let draggable = patchObj.getBoolean('draggable')
				if (draggable != null) {
					markerInfo.set('draggable', draggable)
				}
				let icon = patchObj.getString('icon')
				if (icon != null) {
					markerInfo.set('icon', icon)
				}
				let iconBase64 = patchObj.getString('iconBase64')
				if (iconBase64 != null) {
					markerInfo.set('iconBase64', iconBase64)
				}
				let iconWidth = patchObj.getNumber('iconWidth')
				if (iconWidth != null) {
					markerInfo.set('iconWidth', iconWidth)
				}
				let iconHeight = patchObj.getNumber('iconHeight')
				if (iconHeight != null) {
					markerInfo.set('iconHeight', iconHeight)
				}
				let iconRadius = patchObj.getNumber('iconRadius')
				if (iconRadius != null) {
					markerInfo.set('iconRadius', iconRadius)
				}
				let anchor = patchObj.getString('anchor')
				if (anchor != null) {
					markerInfo.set('anchor', anchor)
				}
				let calloutObj = patchObj.getJSON('callout')
				if (calloutObj != null) {
					markerInfo.set('callout', calloutObj)
				}
			},
			removeMyLocationMarker() {
				if (this.amapViewDelegate == null || this.$el == null) {
					return
				}
				let indexToRemove = -1
				for (let index = 0; index < this.amapViewDelegate!.markersCache.length; index++) {
					let markerInCache = this.amapViewDelegate!.markersCache[index]
					if (markerInCache.get('id') as string == '__pow_my_location__') {
						indexToRemove = index
						runInMain(() => {
							this.$el.removeAnnotation(markerInCache.get('annotation') as MAAnnotation)
						})
						break
					}
				}
				if (indexToRemove != -1) {
					this.amapViewDelegate!.markersCache.splice(indexToRemove, 1)
				}
			},
			applyBuiltInMyLocationRepresentation() {
				if (this.$el == null) {
					return
				}
				let r = MAUserLocationRepresentation()
				if (this.myLocationMarkerEnabled == true) {
					r.image = transparentImage()
					r.showsAccuracyRing = false
					r.lineWidth = 0
					r.fillColor = UIColor.clear
					r.strokeColor = UIColor.clear
				} else {
					r.image = nil
					r.showsAccuracyRing = true
				}
				this.$el.update(r)
			},
			syncMyLocationMarker(lat : number, lng : number, rotate : number) {
				if (this.$el == null || this.amapViewDelegate == null || this.myLocationMarkerEnabled != true || this.myLocationMarkerVisible != true) {
					return
				}
				if (this.myLocationMarkerParams.length == 0) {
					return
				}
				let markerInCache = this.amapViewDelegate!.markersCache.find((marker : Map<string, any>) : boolean => {
					return marker.get('id') as string == '__pow_my_location__'
				})
				if (markerInCache == null) {
					let markerInfo = JSON.parseObject(this.myLocationMarkerParams)
					if (markerInfo == null) {
						return
					}
					markerInfo.set('id', '__pow_my_location__')
					markerInfo.set('title', '自身位置')
					markerInfo.set('lat', lat)
					markerInfo.set('lng', lng)
					markerInfo.set('rotate', rotate)
					if (markerInfo.getString('anchor') == null) {
						markerInfo.set('anchor', 'center')
					}
					let pointAnnotation = MAPointAnnotation()
					pointAnnotation.coordinate = CLLocationCoordinate2D(latitude = lat.toDouble(), longitude = lng.toDouble())
					pointAnnotation.title = '自身位置'
					let markerCache = {
						id: '__pow_my_location__',
						annotation: pointAnnotation,
						info: markerInfo
					}.toMap()
					this.amapViewDelegate!.markersCache.push(markerCache)
					runInMain(() => {
						this.$el.addAnnotation(pointAnnotation)
					})
					return
				}
				let annotation = markerInCache!.get('annotation') as MAPointAnnotation
				annotation.coordinate = CLLocationCoordinate2D(latitude = lat.toDouble(), longitude = lng.toDouble())
				let markerInfo = markerInCache!.get('info') as UTSJSONObject
				markerInfo.set('lat', lat)
				markerInfo.set('lng', lng)
				markerInfo.set('rotate', rotate)
				this.refreshMarkerAnnotation(markerInCache!)
			},
			applyMyLocationTrackingMode(show : boolean, updatingMapCenter : boolean | null) {
				if (this.$el == null) {
					return
				}
				if (show == true && updatingMapCenter == true) {
					this.$el.userTrackingMode = MAUserTrackingMode.follow
				} else {
					this.$el.userTrackingMode = MAUserTrackingMode.none
				}
			},
			setHostPageVisible(visible : boolean) {
				if (this.$el == null) {
					return
				}
				this.$el.isHidden = !visible
			},
			notifyHostPageShow() {
				this.setHostPageVisible(true)
			},
			notifyHostPageHide() {
				this.setHostPageVisible(false)
			},
			applyInitLocationToMap(mapView : MAMapView, location : string) {
				if (location == null || location.length == 0) {
					return
				}
				let parts = location.split(',')
				if (parts.length < 2) {
					return
				}
				let lngRaw = parseFloat(parts[0].trim())
				let latRaw = parseFloat(parts[1].trim())
				if (isNaN(lngRaw) || isNaN(latRaw)) {
					return
				}
				mapView.centerCoordinate = CLLocationCoordinate2D(latitude = latRaw.toDouble(), longitude = lngRaw.toDouble())
				if (parts.length > 2) {
					let zoomRaw = parseFloat(parts[2].trim())
					if (!isNaN(zoomRaw)) {
						mapView.zoomLevel = zoomRaw.toDouble()
					}
				}
			},
			applyInitLocation(location : string) {
				if (this.$el == null) {
					return
				}
				this.applyInitLocationToMap(this.$el, location)
			},
			updateTiandituOverlay() {
				if (this.tiandituController == null) {
					return
				}
				let keyTianditu = this.keyTianditu
				if (keyTianditu == null) {
					keyTianditu = ''
				}
				let useTiandituYingxiang = this.useTianditu == true || this.useTiandituYingxiang == true
				let useTiandituZhuji = this.useTianditu == true || this.useTiandituZhuji == true
				this.tiandituController!.update(useTiandituYingxiang = useTiandituYingxiang, useTiandituZhuji = useTiandituZhuji, keyTianditu = keyTianditu)
			},
			removeUrlTileOverlay(params : string) {
				let paramsObj = JSON.parseObject(params)
				if (paramsObj == null) {
					pluginLog('错误，removeUrlTileOverlay方法需要参数')
					return
				}
				let id = paramsObj.getString('id')
				if (id == null) {
					pluginLog('错误，removeUrlTileOverlay需要参数id')
					return
				}
				let indexToRemove = -1
				for (let index = 0; index < this.tileOverlayCache.length; index++) {
					let tileOverlayInCache = this.tileOverlayCache[index]
					if (tileOverlayInCache.get('id') as string == id) {
						indexToRemove = index
						let tileOverlay = tileOverlayInCache.get('overlay') as MATileOverlay
						runInMain(() => {
							this.$el.remove(tileOverlay)
						})
						break
					}
				}
				if (indexToRemove != -1) {
					this.tileOverlayCache.splice(indexToRemove, 1)
				}
			},
			addUrlTileOverlay(params : string) {
				let paramsObj = JSON.parseObject(params)
				if (paramsObj == null) {
					pluginLog('错误，addUrlTileOverlay方法需要参数')
					return
				}
				let id = paramsObj.getString('id')
				let urlTemplate = paramsObj.getString('urlTemplate')
				if (id == null || urlTemplate == null) {
					pluginLog('错误，addUrlTileOverlay需要参数id和urlTemplate')
					return
				}
				this.removeUrlTileOverlay(`{"id":"${id!}"}`)
				let coordType = paramsObj.getString('coordType')
				let tileOverlay = new PowUrlTemplateTileOverlay(powUrlTemplate = urlTemplate!, coordType = coordType)
				let tileSize = paramsObj.getNumber('tileSize')
				if (tileSize != null) {
					tileOverlay.tileSize = CGSize(width = CGFloat(tileSize!.toDouble()), height = CGFloat(tileSize!.toDouble()))
				}
				tileOverlay.disableOffScreenTileLoading = true
				let tileOverlayCache = {
					id: id,
					overlay: tileOverlay,
					info: paramsObj
				}.toMap()
				this.tileOverlayCache.push(tileOverlayCache)
				runInMain(() => {
					this.$el.add(tileOverlay)
				})
			},
			refreshMarkerAnnotation(markerInCache : Map<string, any>) {
				let annotation = markerInCache.get('annotation') as MAAnnotation
				runInMain(() => {
					this.$el.removeAnnotation(annotation)
					this.$el.addAnnotation(annotation)
				})
			},
			removeMassPointOverlayById(id : string) {
				if (this.amapViewDelegate == null || this.$el == null) {
					return
				}
				let indexToRemove = -1
				for (let index = 0; index < this.amapViewDelegate!.massPointsCache.length; index++) {
					let overlayInCache = this.amapViewDelegate!.massPointsCache[index]
					if (overlayInCache.get('id') as string == id) {
						indexToRemove = index
						let overlayToRemove = overlayInCache.get('overlay') as MAOverlay
						runInMain(() => {
							this.$el.remove(overlayToRemove)
						})
						break
					}
				}
				if (indexToRemove != -1) {
					this.amapViewDelegate!.massPointsCache.splice(indexToRemove, 1)
				}
			},
			buildMassPointItems(itemsArray : Array<UTSJSONObject> | null) : Array<MAMultiPointItem> {
				let multiPointItems = new Array<MAMultiPointItem>()
				if (itemsArray == null) {
					return multiPointItems
				}
				for (let index = 0; index < itemsArray.length; index++) {
					let itemObj = itemsArray[index] as UTSJSONObject
					let lat = itemObj.getNumber('lat')
					let lng = itemObj.getNumber('lng')
					
					if (lat == null || lng == null) {
						continue
					}
					let item = MAMultiPointItem()
					item.coordinate = CLLocationCoordinate2D(latitude = lat.toDouble(), longitude = lng.toDouble())
					let itemId = itemObj.getString('id')
					if (itemId != null) {
						item.customID = itemId
					}
					let title = itemObj.getString('title')
					if (title != null) {
						item.title = title
					}
					let subtitle = itemObj.getString('subtitle')
					if (subtitle != null) {
						item.subtitle = subtitle
					}
					multiPointItems.append(item)
				}
				return multiPointItems
			},
			sameMassPointStyleValue(left : string | null, right : string | null) : boolean {
				return (left == null ? '' : left) == (right == null ? '' : right)
			},
			sameMassPointStyleNumber(left : Number | null, right : Number | null) : boolean {
				if (left == null && right == null) {
					return true
				}
				if (left == null || right == null) {
					return false
				}
				return left.toDouble() == right.toDouble()
			},
			normalizeMassPointRotate(rotate : Number | null) : number {
				if (rotate == null) {
					return 0
				}
				let normalized = parseFloat(`${rotate.toDouble()}`)
				while (normalized >= 360) {
					normalized = normalized - 360
				}
				while (normalized < 0) {
					normalized = normalized + 360
				}
				return parseFloat(`${normalized}`)
			},
			approximateMassPointRotate(rotate : Number | null) : number {
				let bucketSize = 360 / 12
				let normalized = this.normalizeMassPointRotate(rotate)
				let bucketIndex = Math.floor((normalized + bucketSize / 2) / bucketSize) % 12
				return parseFloat(`${bucketIndex * bucketSize}`)
			},
			createMassPointOverlayInfo(itemObj : UTSJSONObject, overlayId : string, bucketRotate : number) : UTSJSONObject {
				let overlayInfo = new UTSJSONObject()
				let anchorText = itemObj.getString('anchor')
				overlayInfo.set('id', overlayId)
				overlayInfo.set('rotate', bucketRotate)
				overlayInfo.set('anchor', anchorText == null ? 'center' : anchorText)
				let icon = itemObj.getString('icon')
				if (icon != null) {
					overlayInfo.set('icon', icon)
				}
				let iconBase64 = itemObj.getString('iconBase64')
				if (iconBase64 != null) {
					overlayInfo.set('iconBase64', iconBase64)
				}
				let iconWidth = itemObj.getNumber('iconWidth')
				if (iconWidth != null) {
					overlayInfo.set('iconWidth', iconWidth)
				}
				let iconHeight = itemObj.getNumber('iconHeight')
				if (iconHeight != null) {
					overlayInfo.set('iconHeight', iconHeight)
				}
				return overlayInfo
			},
			isSameMassPointOverlayGroup(groupInfo : UTSJSONObject, itemObj : UTSJSONObject, bucketRotate : number) : boolean {
				let itemAnchorValue = itemObj.getString('anchor')
				let itemAnchor = itemAnchorValue == null ? 'center' : itemAnchorValue
				let groupRotate = groupInfo.getNumber('rotate')
				return groupRotate != null && groupRotate.toDouble() == bucketRotate &&
					this.sameMassPointStyleValue(groupInfo.getString('icon'), itemObj.getString('icon')) &&
					this.sameMassPointStyleValue(groupInfo.getString('iconBase64'), itemObj.getString('iconBase64')) &&
					this.sameMassPointStyleNumber(groupInfo.getNumber('iconWidth'), itemObj.getNumber('iconWidth')) &&
					this.sameMassPointStyleNumber(groupInfo.getNumber('iconHeight'), itemObj.getNumber('iconHeight')) &&
					this.sameMassPointStyleValue(groupInfo.getString('anchor'), itemAnchor)
			},
			copyMassPointStyleFields(targetObj : UTSJSONObject, sourceObj : UTSJSONObject) {
				if (targetObj.getString('icon') == null) {
					let icon = sourceObj.getString('icon')
					if (icon != null) {
						targetObj.set('icon', icon)
					}
				}
				if (targetObj.getString('iconBase64') == null) {
					let iconBase64 = sourceObj.getString('iconBase64')
					if (iconBase64 != null) {
						targetObj.set('iconBase64', iconBase64)
					}
				}
				if (targetObj.getNumber('iconWidth') == null) {
					let iconWidth = sourceObj.getNumber('iconWidth')
					if (iconWidth != null) {
						targetObj.set('iconWidth', iconWidth)
					}
				}
				if (targetObj.getNumber('iconHeight') == null) {
					let iconHeight = sourceObj.getNumber('iconHeight')
					if (iconHeight != null) {
						targetObj.set('iconHeight', iconHeight)
					}
				}
				if (targetObj.getString('anchor') == null) {
					let anchor = sourceObj.getString('anchor')
					if (anchor != null) {
						targetObj.set('anchor', anchor)
					}
				}
				if (targetObj.getNumber('rotate') == null) {
					let rotate = sourceObj.getNumber('rotate')
					if (rotate != null) {
						targetObj.set('rotate', rotate)
					}
				}
			},
			normalizeMassPointItems(paramsObjArray : Array<UTSJSONObject>) : Array<UTSJSONObject> {
				let normalizedItems = [] as Array<UTSJSONObject>
				for (let i = 0; i < paramsObjArray.length; i++) {
					let paramsObj = paramsObjArray[i] as UTSJSONObject
					let groupedItems = paramsObj.getArray('items') as Array<UTSJSONObject> | null
					if (groupedItems == null) {
						groupedItems = paramsObj.getArray('points') as Array<UTSJSONObject> | null
					}
					if (groupedItems == null) {
						normalizedItems.push(paramsObj)
						continue
					}
					for (let itemIndex = 0; itemIndex < groupedItems.length; itemIndex++) {
						let normalizedItem = groupedItems[itemIndex] as UTSJSONObject
						this.copyMassPointStyleFields(normalizedItem, paramsObj)
						normalizedItems.push(normalizedItem)
					}
				}
				pluginLog(`[mass-ios] normalizeMassPointItems input=${paramsObjArray.length} output=${normalizedItems.length}`)
				if (normalizedItems.length > 0) {
					let sampleItem = normalizedItems[0]
					pluginLog(`[mass-ios] normalize sample id=${sampleItem.getString('id')} lat=${sampleItem.getNumber('lat')} lng=${sampleItem.getNumber('lng')} rotate=${sampleItem.getNumber('rotate')} icon=${sampleItem.getString('icon')}`)
				}
				return normalizedItems
			},
			buildMassPointOverlayGroups(paramsObjArray : Array<UTSJSONObject>) : Array<Map<string, any>> {
				let overlayGroupIds = [] as Array<string>
				let overlayGroupInfos = [] as Array<UTSJSONObject>
				let overlayGroupItems = [] as Array<Array<UTSJSONObject>>
				for (let i = 0; i < paramsObjArray.length; i++) {
					let itemObj = paramsObjArray[i] as UTSJSONObject
					let lat = itemObj.getNumber('lat')
					let lng = itemObj.getNumber('lng')
					if (lat == null || lng == null) {
						continue
					}
					let bucketRotate = this.approximateMassPointRotate(itemObj.getNumber('rotate'))
					let matchedGroupIndex : number = -1
					for (let groupIndex = 0; groupIndex < overlayGroupInfos.length; groupIndex++) {
						let groupInfo = overlayGroupInfos[groupIndex]
						if (this.isSameMassPointOverlayGroup(groupInfo, itemObj, bucketRotate)) {
							matchedGroupIndex = groupIndex
							break
						}
					}
					if (matchedGroupIndex == -1) {
						let newGroupIndex = parseFloat(`${overlayGroupInfos.length}`)
						let overlayId = `__pow_mass_group_${overlayGroupInfos.length}_${bucketRotate}`
						overlayGroupIds.push(overlayId)
						overlayGroupInfos.push(this.createMassPointOverlayInfo(itemObj, overlayId, bucketRotate))
						overlayGroupItems.push([] as Array<UTSJSONObject>)
						matchedGroupIndex = newGroupIndex
					}
					overlayGroupItems[matchedGroupIndex].push(itemObj)
				}
				let overlayGroups = [] as Array<Map<string, any>>
				for (let index = 0; index < overlayGroupInfos.length; index++) {
					overlayGroups.push({
						id: overlayGroupIds[index],
						info: overlayGroupInfos[index],
						items: overlayGroupItems[index]
					}.toMap())
				}
				pluginLog(`[mass-ios] buildMassPointOverlayGroups items=${paramsObjArray.length} groups=${overlayGroups.length}`)
				for (let index = 0; index < overlayGroups.length && index < 3; index++) {
					let group = overlayGroups[index]
					let groupInfo = group.get('info') as UTSJSONObject
					let groupItems = group.get('items') as Array<UTSJSONObject>
					pluginLog(`[mass-ios] group[${index}] id=${group.get('id') as string} size=${groupItems.length} rotate=${groupInfo.getNumber('rotate')} icon=${groupInfo.getString('icon')}`)
				}
				return overlayGroups
			},
			replaceMassPoints(paramsObjArray : Array<UTSJSONObject>) {
				let overlayGroups = this.buildMassPointOverlayGroups(this.normalizeMassPointItems(paramsObjArray))
				pluginLog(`[mass-ios] replaceMassPoints groups=${overlayGroups.length}`)
				this.removeAllMassPoints()
				for (let i = 0; i < overlayGroups.length; i++) {
					let overlayGroup = overlayGroups[i]
					let overlayId = overlayGroup.get('id') as string
					let overlayInfo = overlayGroup.get('info') as UTSJSONObject
					let groupItems = overlayGroup.get('items') as Array<UTSJSONObject>
					pluginLog(`[mass-ios] add overlay id=${overlayId} items=${groupItems.length} rotate=${overlayInfo.getNumber('rotate')} icon=${overlayInfo.getString('icon')}`)
					let overlay = MAMultiPointOverlay(multiPointItems = this.buildMassPointItems(groupItems))!
					let overlayCache = {
						id: overlayId,
						overlay: overlay,
						info: overlayInfo,
						items: groupItems
					}.toMap()
					this.amapViewDelegate!.massPointsCache.push(overlayCache)
					runInMain(() => {
						this.$el.add(overlay)
					})
				}
			},
			addMassPoints(params : string) {
				let paramsObjArray = JSON.parseArray(params) as Array<UTSJSONObject> | null
				if (paramsObjArray == null) {
					pluginLog('错误，addMassPoints方法需要参数数组')
					return
				}
				this.replaceMassPoints(paramsObjArray)
			},
			updateMassPoints(params : string) {
				let paramsObjArray = JSON.parseArray(params) as Array<UTSJSONObject> | null
				if (paramsObjArray == null) {
					pluginLog('错误，updateMassPoints方法需要参数数组')
					return
				}
				this.replaceMassPoints(paramsObjArray)
			},
			removeSomeMassPoints(params : string) {
				let paramsObjArray = JSON.parseArray(params) as Array<UTSJSONObject> | null
				if (paramsObjArray == null) {
					pluginLog('错误，removeSomeMassPoints方法需要参数数组')
					return
				}
				let removeIds = [] as Array<string>
				for (let i = 0; i < paramsObjArray.length; i++) {
					let paramsObj = paramsObjArray[i] as UTSJSONObject
					let id = paramsObj.getString('id')
					if (id != null) {
						removeIds.push(id)
					}
				}
				if (removeIds.length == 0) {
					return
				}
				let remainingItems = [] as Array<UTSJSONObject>
				for (let index = 0; index < this.amapViewDelegate!.massPointsCache.length; index++) {
					let overlayInCache = this.amapViewDelegate!.massPointsCache[index]
					let cachedItems = overlayInCache.get('items') as Array<UTSJSONObject> | null
					if (cachedItems == null) {
						continue
					}
					for (let itemIndex = 0; itemIndex < cachedItems.length; itemIndex++) {
						let itemObj = cachedItems[itemIndex] as UTSJSONObject
						let itemId = itemObj.getString('id')
						if (itemId == null || removeIds.indexOf(itemId) == -1) {
							remainingItems.push(itemObj)
						}
					}
				}
				this.replaceMassPoints(remainingItems)
			},
			removeAllMassPoints() {
				if (this.amapViewDelegate == null || this.$el == null) {
					return
				}
				for (let index = this.amapViewDelegate!.massPointsCache.length - 1; index >= 0; index--) {
					let overlayInCache = this.amapViewDelegate!.massPointsCache[index]
					let overlayToRemove = overlayInCache.get('overlay') as MAOverlay
					runInMain(() => {
						this.$el.remove(overlayToRemove)
					})
				}
				this.amapViewDelegate!.massPointsCache.splice(0, this.amapViewDelegate!.massPointsCache.length)
			},
			changeCameraDegree(params: string){
				pluginLog('调整相机倾斜角度');
			    let paramsObj = JSON.parseObject(params)
				if (paramsObj == null) {
					pluginLog('错误，changeCameraDegree方法需要参数')
					return
				}
				if (paramsObj!['degree'] == null) {
					pluginLog('错误，changeCameraDegree需要参数 degree');
					return
				}
				let degree = paramsObj!.getNumber('degree')
				pluginLog(`插件层调整相机到${degree}度`);
				runInMain(() => {
					this.$el.setCameraDegree(CGFloat(degree!.toFloat()), animated=true, duration=0.3)
				})
			},
			showHeatMap(params : string) {
				pluginLog(`showHeatMap调用`);
				let paramsObj = JSON.parseObject(params)
				if (paramsObj == null) {
					pluginLog('错误，showHeatMap方法需要参数')
					return
				}
				if (paramsObj!['points'] == null) {
					pluginLog('错误，showHeatMap方法需要参数points')
					return
				}
				if (paramsObj!['gradient'] == null) {
					pluginLog('错误，showHeatMap方法需要参数gradient')
					return
				}
				let pointsArray = paramsObj!.getArray('points')! as Array<UTSJSONObject>
				let nodeList = new Array<MAHeatMapNode>()
				for (let i = 0; i < pointsArray.length; i++) {
					let heatMapNode = MAHeatMapNode()
					let pointsObj = pointsArray[i] as UTSJSONObject
					if (pointsObj['intensity'] != null) {
						let intensity = pointsObj.getNumber('intensity')!.toFloat()
						heatMapNode.intensity = intensity
					}
					if (pointsObj['lat'] == null || pointsObj['lng'] == null) {
						pluginLog(`第${i}个参数经纬度是0，跳过`)
						continue
					}
					let lat = pointsObj.getNumber('lat')!.toDouble()
					let lng = pointsObj.getNumber('lng')!.toDouble()
					heatMapNode.coordinate = CLLocationCoordinate2D(latitude = lat, longitude = lng)
					nodeList.append(heatMapNode)
				}
				let gradient = paramsObj!.getJSON('gradient')!
				if (gradient['colors'] == null || gradient['startPoints'] == null) {
					pluginLog('错误，gradient需要参数colors和startPoints')
					return
				}
				let colorsInput = gradient.getArray('colors')! as Array<string>
				let startPointsInput = gradient.getArray('startPoints')! as Array<number>
				if(colorsInput.length != startPointsInput.length){
					pluginLog('错误，gradient参数colors和startPoints长度不一致')
					return
				}
				let colors = new Array<UIColor>()
				let startPoints = new Array<Number>()
				for (let i = 0; i < colorsInput.length; i++) {
					let color = colorsInput[i] as String
					let startPoint = startPointsInput[i] as number
					colors.append(parseColorForOverlay(color))
					startPoints.append(startPoint)
				}
				let gradientOfNode = MAHeatMapGradient(color=colors, andWithStartPoints= startPoints)
				let heatMapOverlay = MAHeatMapTileOverlay()
				heatMapOverlay.data = nodeList
				heatMapOverlay.gradient = gradientOfNode
				this.heatMapOverlay = heatMapOverlay
				this.$el.add(heatMapOverlay)
			},
			removeHeatMap(){
				if (this.heatMapOverlay != null) {
					this.$el.remove(this.heatMapOverlay!)
					this.heatMapOverlay = null
				}
			},

	            setMyLocationIcon(params : string) {
					pluginLog(`setMyLocationIcon调用 ${params}`);
					let paramsObj = JSON.parseObject(params)
				if (paramsObj == null) {
					pluginLog('错误，setMyLocationIcon方法需要参数')
					return
				}
					let icon = paramsObj!.getString('icon')
					let iconBase64 = paramsObj!.getString('iconBase64')
					if (icon == null && iconBase64 == null) {
						pluginLog('参数为空,恢复默认图标')
						this.myLocationMarkerEnabled = false
						this.myLocationMarkerParams = ''
						this.removeMyLocationMarker()
						this.applyBuiltInMyLocationRepresentation()
						return
					}
					this.myLocationMarkerEnabled = true
					this.myLocationMarkerParams = params
					this.applyBuiltInMyLocationRepresentation()
				},
			mapScreenshot() {
				let amap = this.$el
				let cb : ((img ?: UIImage, status : Int) => Void) | null = (img ?: UIImage, status : Int) => {
					// state表示地图此时是否完整，0-不完整，1-完整
					let fileManager = FileManager.default
					let documentsURL = fileManager.urls(for = FileManager.SearchPathDirectory.documentDirectory, in = FileManager.SearchPathDomainMask.userDomainMask).first!
					let filename = `powuts_${new Date().valueOf()}.png`
					let filePath = documentsURL.appendingPathComponent(filename)
					pluginLog(`截图文件路径：${filePath}`);
					let imageData = img!.pngData()!
					UTSiOS.try(imageData.write(to = filePath), "?")
					pluginLog(`截图文件保存完成，开始回调`)
					let detailObj = {
						'path': filePath,
						'hasGrid': status == 0,
						'timestamp': new Date().valueOf()
					}
					let res = new Map<string, any>()
					res['detail'] = JSON.stringify(detailObj)
					this.$emit("mapScreenshotRes", res)
				}
				runInMain(() => {
					amap.takeSnapshot(in = amap.bounds, withCompletionBlock = cb)
				})
			},
			changeLanguage(params : string) {
				pluginLog('设置地图语言', params)
				let paramsObj = JSON.parseObject(params)
				if (paramsObj == null) {
					pluginLog('错误，changeLanguage方法需要参数')
					return
				}
				let switchToLanguage = paramsObj!.getString('switchToLanguage')
				if (switchToLanguage == null) {
					pluginLog('错误，changeLanguage方法需要参数switchToLanguage')
					return
				}

				if (switchToLanguage == '中') {
					this.$el.mapLanguage = 0
				} else {
					this.$el.mapLanguage = 1
				}
			},
			addMoveAnimation(params : string) {
				pluginLog('设置点位平滑移动：', params)
				let paramsObj = JSON.parseObject(params)
				if (paramsObj == null) {
					pluginLog('错误，addMoveAnimation方法需要参数')
					return
				}
				let id = paramsObj!.getString('id')
				if (id == null) {
					pluginLog('错误，addMoveAnimation方法需要参数id')
					return
				}
				let points = paramsObj!.getArray('points') as Array<string>
				if (points == null) {
					pluginLog('错误，addMoveAnimation方法需要参数points')
					return
				}
				let duration = paramsObj!.getNumber('duration')
				if (duration == null) {
					pluginLog('错误，addMoveAnimation方法需要参数duration')
					return
				}
				let removeMarkerWhenFinish = paramsObj!.getBoolean('removeMarkerWhenFinish')
				let hasMoveCallout = paramsObj!.getJSON('callout') != null
				// 缺省 true：与历史行为一致，沿路径自动旋转；false 时图标朝向固定
				let autoRotateParam = paramsObj!.getBoolean('autoRotate')
				let autoRotate = autoRotateParam != false

				runInMain(() => {
					for (let removePass = 0; removePass < 2; removePass++) {
						let idToRemove = removePass == 0 ? id! : `${id!}_callout`
						let oldMarkerIndex = -1
						this.amapViewDelegate!.markersCache.some((marker : Map<string, any>, index : number) : boolean => {
							if (marker.get('id') as string == idToRemove) {
								oldMarkerIndex = index
								this.$el.removeAnnotation(marker.get('annotation') as MAAnnotation)
								return true
							}
							return false
						})
						if (oldMarkerIndex != -1) {
							this.amapViewDelegate!.markersCache.splice(oldMarkerIndex, 1)
						}
					}
					if (this.moveAnimationController != null) {
						this.moveAnimationController!.remove(id = id!)
					}
					let animateAnnotation = new PowMoveAnimatedAnnotation()
					animateAnnotation.autoRotateEnabled = autoRotate
					let initPointLng = parseFloat(points[0].split(',')[0].trim()).toDouble()
					let initPointLat = parseFloat(points[0].split(',')[1].trim()).toDouble()
					animateAnnotation.coordinate = CLLocationCoordinate2D(latitude = initPointLat, longitude = initPointLng)
					if (hasMoveCallout == true) {
						paramsObj!.set('_moveIconOnly', true)
					}
					let markerInCache = {
						id: id,
						annotation: animateAnnotation,
						info: paramsObj
					}.toMap()

					this.amapViewDelegate!.markersCache.push(markerInCache)
					this.$el.addAnnotation(animateAnnotation)
					var calloutAnnotation : MAPointAnnotation | null = null
					if (hasMoveCallout == true) {
						calloutAnnotation = new MAPointAnnotation()
						calloutAnnotation!.coordinate = animateAnnotation.coordinate
						let calloutInfo = JSON.parseObject(params)!
						calloutInfo.set('_moveCalloutOnly', true)
						let calloutMarkerInCache = {
							id: `${id!}_callout`,
							annotation: calloutAnnotation,
							info: calloutInfo
						}.toMap()
						this.amapViewDelegate!.markersCache.push(calloutMarkerInCache)
						this.$el.addAnnotation(calloutAnnotation!)
					}
					if (this.moveAnimationController == null) {
						this.moveAnimationController = new PowAmapAllMoveAnimationController()
					}
					if (calloutAnnotation != null) {
						this.moveAnimationController!.followCallout(id = id!, sourceAnnotation = animateAnnotation, calloutAnnotation = calloutAnnotation!, duration = duration!.toDouble())
					}
					this.moveAnimationController!.addMoveAnimation(id = id!, lnglatString = points, animateAnnotation = animateAnnotation, duration = duration!.toDouble(), removeMarkerWhenFinish = removeMarkerWhenFinish == true, finishCallback = (finish : boolean) => {
						pluginLog('插件层收到动画结束', id)
						if (removeMarkerWhenFinish == true) {
							pluginLog('移除marker', id)
							if (this.moveAnimationController != null) {
								this.moveAnimationController!.remove(id = id!)
							}
							let markerIndexToRemove = -1
							this.amapViewDelegate!.markersCache.some((marker : Map<string, any>, index : number) : boolean => {
								if (marker.get('id') as string == id) {
									markerIndexToRemove = index
									pluginLog(`找到id为${marker.get('id')}的marker，index是:${index}`)
									return true
								} else {
									return false
								}
							})
							pluginLog(`删除index是${markerIndexToRemove}的marker`)
							if (markerIndexToRemove != -1) {
								this.amapViewDelegate!.markersCache.splice(markerIndexToRemove, 1)
							}
							this.$el.removeAnnotation(animateAnnotation)
							if (calloutAnnotation != null) {
								let calloutIndexToRemove = -1
								this.amapViewDelegate!.markersCache.some((marker : Map<string, any>, index : number) : boolean => {
									if (marker.get('id') as string == `${id!}_callout`) {
										calloutIndexToRemove = index
										return true
									}
									return false
								})
								if (calloutIndexToRemove != -1) {
									this.amapViewDelegate!.markersCache.splice(calloutIndexToRemove, 1)
								}
								this.$el.removeAnnotation(calloutAnnotation!)
							}
						}
					})
				})
			},
			setMapType(params : string) {
				pluginLog('设置地图图层类型：', params)
				let paramsObj = JSON.parseObject(params)
				if (paramsObj == null) {
					pluginLog('错误，setMapType方法需要参数')
					return
				}
				let mapType = paramsObj!.getString('mapType')
				if (mapType == null) {
					pluginLog('错误，setMapType方法需要参数mapType')
					return
				}
				if (mapType!.toLowerCase() == 'normal') {
					this.$el.mapType = MAMapType.standard
				} else if (mapType!.toLowerCase() == 'navi') {
					this.$el.mapType = MAMapType.navi
				} else if (mapType!.toLowerCase() == 'satellite') {
					this.$el.mapType = MAMapType.satellite
				} else if (mapType!.toLowerCase() == 'night') {
					this.$el.mapType = MAMapType.standardNight
				} else if (mapType!.toLowerCase() == 'bus') {
					this.$el.mapType = MAMapType.bus
				} else if (mapType!.toLowerCase() == 'navinight') {
					this.$el.mapType = MAMapType.naviNight
				}

			},
			setCustomMapStyle(params : string) {
				pluginLog('设置自定义地图样式：', params)
				let paramsObj = JSON.parseObject(params)
				if (paramsObj == null) {
					pluginLog('错误，setCustomMapStyle方法需要参数')
					return
				}
				let enable = true
				if (paramsObj!['enable'] != null) {
					enable = paramsObj.getBoolean('enable')!
				}
				let styleId = paramsObj.getString('styleId')
				if (styleId != null && styleId.length == 0) {
					styleId = null
				}
				let styleDataPath = paramsObj.getString('styleDataPath')
				if (styleDataPath == null) {
					styleDataPath = paramsObj.getString('styleData')
				}
				if (styleDataPath != null && styleDataPath.length == 0) {
					styleDataPath = null
				}
				let styleExtraPath = paramsObj.getString('styleExtraPath')
				if (styleExtraPath == null) {
					styleExtraPath = paramsObj.getString('styleExtraData')
				}
				if (styleExtraPath != null && styleExtraPath.length == 0) {
					styleExtraPath = null
				}
				let styleTexturePath = paramsObj.getString('styleTexturePath')
				if (styleTexturePath == null) {
					styleTexturePath = paramsObj.getString('styleTextureData')
				}
				if (styleTexturePath != null && styleTexturePath.length == 0) {
					styleTexturePath = null
				}
				if (styleId == null && styleDataPath == null && styleExtraPath == null && styleTexturePath == null) {
					pluginLog('错误，setCustomMapStyle需要参数styleId或styleData/styleExtraData/styleTextureData')
					return
				}
				runInMain(() => {
					let options = MAMapCustomStyleOptions()
					if (styleId != null) {
						options.styleId = styleId
					}
					if (styleDataPath != null) {
						let styleData = NSData(contentsOfFile = styleDataPath!)
						if (styleData != null) {
							options.styleData = styleData as Data
						}
					}
					if (styleExtraPath != null) {
						let styleExtraData = NSData(contentsOfFile = styleExtraPath!)
						if (styleExtraData != null) {
							options.styleExtraData = styleExtraData as Data
						}
					}
					if (styleTexturePath != null) {
						let styleTextureData = NSData(contentsOfFile = styleTexturePath!)
						if (styleTextureData != null) {
							options.styleTextureData = styleTextureData as Data
						}
					}
					this.$el.setCustomMapStyleOptions(options)
					this.$el.customMapStyleEnabled = enable
				})
			},
			showScaleSize(show : boolean) {
				pluginLog(`设置是否展示比例尺：${show}`)
				this.$el.showsScale = show
			},
			setVisibleIncludeMarkers(params : string) {
				pluginLog('缩放地图范围')
				let mapRectObj = JSON.parseObject(params)
				if (mapRectObj == null) {
					pluginLog('错误，setVisibleIncludeMarkers方法需要参数')
					return
				}
				pluginLog('读取参数');
				let paddingLeft = mapRectObj!.getNumber('paddingLeft')
				let paddingRight = mapRectObj!.getNumber('paddingRight')
				let paddingTop = mapRectObj!.getNumber('paddingTop')
				let paddingBottom = mapRectObj!.getNumber('paddingBottom')
				let markers = mapRectObj!.getArray('markers') as Array<UTSJSONObject>
				if (markers == null) {
					pluginLog('错误，drawPolygon需要传入markers参数');
					return
				}
				let animated = mapRectObj!.getBoolean('animated')
				if (animated == null) {
					animated = false
				}
				pluginLog('读取到edge，开始读取markers');
				let markerList = new Array<MAAnnotation>()
				for (let index = 0; index < markers.length; index++) {
					let oneMarker = markers[index]
					let markerId = oneMarker.getString('id')
					this.amapViewDelegate!.markersCache.some((marker : Map<string, any>, index : number) : boolean => {
						if (marker.get('id') as string == markerId) {
							markerList.push(marker.get('annotation') as MAAnnotation)
							pluginLog(`找到id为${marker.get('id')}的marker，index是:${index}`)
							return true
						} else {
							return false
						}
					})
				}
				pluginLog(`找到了markers数量:${markerList.length}`);
				if (paddingLeft == null) {
					paddingLeft = 0
				}
				if (paddingRight == null) {
					paddingRight = 0
				}
				if (paddingTop == null) {
					paddingTop = 0
				}
				if (paddingBottom == null) {
					paddingBottom = 0
				}

				let edge = UIEdgeInsets(top = CGFloat(paddingTop!.toFloat()) / UIScreen.main.scale, left = CGFloat(paddingLeft!.toFloat()) / UIScreen.main.scale, bottom = CGFloat(paddingBottom!.toFloat()) / UIScreen.main.scale, right = CGFloat(paddingRight!.toFloat()) / UIScreen.main.scale)
				runInMain(() => {
					this.$el.showAnnotations(markerList, edgePadding = edge, animated = animated!)
				})

			},
			drawPolygon(params : string) {
				pluginLog('绘制多边形')
				let polygonObj = JSON.parseObject(params)
				if (polygonObj == null) {
					pluginLog('错误，drawPolygon方法需要参数')
					return
				}

				let id = polygonObj!.getString('id')
				if (id == null) {
					pluginLog('错误，drawPolygon方法需要id参数')
					return
				}
				pluginLog(`id 不为空，插件层添加多边形:${params}`)
				let points = polygonObj!.getArray('points') as Array<string>
				if (points == null) {
					pluginLog('错误，drawPolygon需要传入points参数');
					return
				}

				runInMain(() => {
					for (let index = 0; index < this.amapViewDelegate!.polygonsCache.length; index++) {
						let polygonInCache = this.amapViewDelegate!.polygonsCache[index]
						let polygonIdInCache = polygonInCache.get('id') as string
						if (polygonIdInCache == id) {
							let polygonExisted = polygonInCache.get('polygon') as MAPolygon
							updatePolygonWithLnglatStringArray(polygon = polygonExisted, lnglatString = points)
							polygonInCache.set('info', polygonObj)
							return
						}
					}
					let polygon = polygonWithLnglatStringArray(lnglatString = points)
					if (polygon == null) {
						pluginLog(`创建多边形失败，id:${id}`)
						return
					}
					let polygonCache = {
						id: id,
						polygon: polygon,
						info: polygonObj
					}.toMap()
					this.amapViewDelegate!.polygonsCache.push(polygonCache)
					this.$el.add(polygon)
				})
				pluginLog(`添加多边形${id}成功`)
			},
			updatePolygonPoints(params : string) {
				let polygonObj = JSON.parseObject(params)
				if (polygonObj == null) {
					pluginLog('错误，updatePolygonPoints方法需要参数')
					return
				}
				let id = polygonObj!.getString('id')
				if (id == null) {
					pluginLog('错误，updatePolygonPoints方法需要id参数')
					return
				}
				let points = polygonObj!.getArray('points') as Array<string>
				if (points == null) {
					pluginLog('错误，updatePolygonPoints需要传入points参数')
					return
				}
				runInMain(() => {
					for (let index = 0; index < this.amapViewDelegate!.polygonsCache.length; index++) {
						let polygonInCache = this.amapViewDelegate!.polygonsCache[index]
						let lineIdInCache = polygonInCache.get('id') as string
						if (lineIdInCache == id) {
							let polygon = polygonInCache.get('polygon') as MAPolygon
							updatePolygonWithLnglatStringArray(polygon = polygon, lnglatString = points)
							polygonInCache.set('info', polygonObj)
							break
						}
					}
				})
			},
			removePolygon(params : string) {
				let polygonObj = JSON.parseObject(params)
				if (polygonObj == null) {
					pluginLog('错误，removePolygon方法需要line参数')
					return
				}
				let idToRemove = polygonObj!.getString('id')
				if (idToRemove == null) {
					pluginLog('错误，removePolygon方法需要id参数')
					return
				}
				runInMain(() => {
					let indexToRemove = -1
					for (let index = 0; index < this.amapViewDelegate!.polygonsCache.length; index++) {
						let polygonInCache = this.amapViewDelegate!.polygonsCache[index]
						let lineIdInCache = polygonInCache.get('id') as string
						if (lineIdInCache == idToRemove) {
							pluginLog(`找到并删除指定id的多边形：${idToRemove}`);
							let polygon = polygonInCache.get('polygon') as MAPolygon
							this.$el.remove(polygon)
							indexToRemove = index
							break
						}
					}
					if (indexToRemove != -1) {
						this.amapViewDelegate!.polygonsCache.splice(indexToRemove, 1)
					}
				})
			},
			removeAllPolygons() {
				pluginLog('删除所有多边形')
				for (let index = 0; index < this.amapViewDelegate!.polygonsCache.length; index++) {
					let polygonInCache = this.amapViewDelegate!.polygonsCache[index]
					let polygonIdInCache = polygonInCache.get('id') as string
					pluginLog(`删除指定id的多边形：${polygonIdInCache}`)
					let polygon = polygonInCache.get('polygon') as MAPolygon
					this.$el.remove(polygon)
				}
				while (this.amapViewDelegate!.polygonsCache.length > 0) {
					this.amapViewDelegate!.polygonsCache.pop()
				}
			},
			removeAllCircles() {
				pluginLog('删除所有圆形')
				for (let index = 0; index < this.amapViewDelegate!.circlesCache.length; index++) {
					let circleInCache = this.amapViewDelegate!.circlesCache[index]
					let circleIdInCache = circleInCache.get('id') as string
					pluginLog(`删除指定id的圆形：${circleIdInCache}`)
					let circle = circleInCache.get('circle') as MACircle
					this.$el.remove(circle)
				}
				while (this.amapViewDelegate!.circlesCache.length > 0) {
					this.amapViewDelegate!.circlesCache.pop()
				}
			},
			removeCircle(params : string) {
				let circleObj = JSON.parseObject(params)
				if (circleObj == null) {
					pluginLog('错误，removeCircle方法需要参数')
					return
				}
				let idToRemove = circleObj!.getString('id')
				if (idToRemove == null) {
					pluginLog('错误，removeCircle方法需要id参数')
					return
				}
				runInMain(() => {
					let indexOfCircleToRemove = -1
					for (let index = 0; index < this.amapViewDelegate!.circlesCache.length; index++) {
						let circleInCache = this.amapViewDelegate!.circlesCache[index]
						let lineIdInCache = circleInCache.get('id') as string
						if (lineIdInCache == idToRemove) {
							pluginLog(`找到并删除指定id的折线：${idToRemove}`);
							let circle = circleInCache.get('circle') as MACircle
							this.$el.remove(circle)
							indexOfCircleToRemove = index
							break
						}
					}
					if (indexOfCircleToRemove != -1) {
						this.amapViewDelegate!.circlesCache.splice(indexOfCircleToRemove, 1)
					}
				})
			},
			drawCircle(params : string) {
				let circleObj = JSON.parseObject(params)
				if (circleObj == null) {
					pluginLog('错误，drawCircle方法需要circle参数')
					return
				}

				let id = circleObj!.getString('id')
				if (id == null) {
					pluginLog('错误，drawCircle方法需要id参数')
					return
				}
				pluginLog(`id 不为空，插件层添加圆形:${params}`)
				let lat = circleObj!.getNumber('lat')
				let lng = circleObj!.getNumber('lng')
				let radius = circleObj!.getNumber('radius')
				if (lat == null || lng == null || radius == null) {
					pluginLog('错误，drawCircle需要传入lat, lng, radius参数')
					return
				}

				let centerCoord = new CLLocationCoordinate2D(latitude = lat!.toDouble(), longitude = lng!.toDouble())
				let circle = new MACircle(center = centerCoord, radius = radius!.toDouble())
				let circleCache = {
					id: id,
					circle: circle,
					info: circleObj
				}.toMap()
				runInMain(() => {
					this.amapViewDelegate!.circlesCache.push(circleCache)
					this.$el.add(circle)
				})
			},
			removeAllPolylines() {
				pluginLog('删除所有折线')
				for (let index = 0; index < this.amapViewDelegate!.polylinesCache.length; index++) {
					let lineInCache = this.amapViewDelegate!.polylinesCache[index]
					let lineIdInCache = lineInCache.get('id') as string
					pluginLog(`删除指定id的折线：${lineIdInCache}`)
					let polyline = lineInCache.get('polyline') as MAOverlay
					this.$el.remove(polyline)
				}
				while (this.amapViewDelegate!.polylinesCache.length > 0) {
					this.amapViewDelegate!.polylinesCache.pop()
				}
			},
			removePolyline(params : string) {
				let lineObj = JSON.parseObject(params)
				if (lineObj == null) {
					pluginLog('错误，removePolyline方法需要line参数')
					return
				}
				let idToRemove = lineObj!.getString('id')
				if (idToRemove == null) {
					pluginLog('错误，removePolyline方法需要id参数')
					return
				}
				runInMain(() => {
					let indexOfLineToRemove = -1
					for (let index = 0; index < this.amapViewDelegate!.polylinesCache.length; index++) {
						let lineInCache = this.amapViewDelegate!.polylinesCache[index]
						let lineIdInCache = lineInCache.get('id') as string
						if (lineIdInCache == idToRemove) {
							pluginLog(`找到并删除指定id的折线：${idToRemove}`);
							let polyline = lineInCache.get('polyline') as MAOverlay
							this.$el.remove(polyline)
							indexOfLineToRemove = index
							break
						}
					}
					if (indexOfLineToRemove != -1) {
						this.amapViewDelegate!.polylinesCache.splice(indexOfLineToRemove, 1)
					}
				})

			},
			drawPolyline(params : string) {
				let lineObj = JSON.parseObject(params)
				if (lineObj == null) {
					pluginLog('错误，drawPolyline方法需要line参数')
					return
				}

				let id = lineObj!.getString('id')
				if (id == null) {
					pluginLog('错误，drawPolyline方法需要id参数')
					return
				}
				pluginLog(`id 不为空，插件层添加折线:${params}`)
				let points = lineObj!.getArray('points') as Array<string>
				if (points == null) {
					pluginLog('错误，line需要传入points参数');
					return
				}

				let strokeColors = getPolylineStrokeColors(lineObj!)
				let useMultiPolyline = strokeColors != null
				runInMain(() => {
					for (let index = 0; index < this.amapViewDelegate!.polylinesCache.length; index++) {
						let polylineInCache = this.amapViewDelegate!.polylinesCache[index]
						let polylineIdInCache = polylineInCache.get('id') as string
						if (polylineIdInCache == id) {
							let polylineExisted = polylineInCache.get('polyline') as MAOverlay
							if (polylineExisted instanceof MAMultiPolyline && useMultiPolyline) {
								let multiPolylineExisted = polylineExisted as MAMultiPolyline
								updateMultiPolylineWithLnglatStringArray(polyline = multiPolylineExisted, lnglatString = points, segmentColorCount = strokeColors!.length)
							} else if (polylineExisted instanceof MAPolyline && !useMultiPolyline) {
								let basicPolylineExisted = polylineExisted as MAPolyline
								updatePolylineWithLnglatStringArray(polyline = basicPolylineExisted, lnglatString = points)
							} else {
								pluginLog(`错误，折线${id}已存在且类型不一致，当前不支持用同一个id切换折线类型`)
								return
							}
							polylineInCache.set('info', lineObj)
							return
						}
					}
					let polyline : MAOverlay | null = useMultiPolyline
						? multiPolylineWithLnglatStringArray(lnglatString = points, segmentColorCount = strokeColors!.length)
						: polylineWithLnglatStringArray(lnglatString = points)
					if (polyline == null) {
						pluginLog(`绘制折线失败，id:${id}`)
						return
					}
					let polylineCache = {
						id: id,
						polyline: polyline,
						info: lineObj
					}.toMap()
					this.amapViewDelegate!.polylinesCache.push(polylineCache)
					this.$el.add(polyline)
				})
				pluginLog(`添加折线${id}成功`)
			},
			updatePolylinePoints(params : string) {
				let lineObj = JSON.parseObject(params)
				if (lineObj == null) {
					pluginLog('错误，updatePolylinePoints方法需要line参数')
					return
				}
				let id = lineObj!.getString('id')
				if (id == null) {
					pluginLog('错误，updatePolylinePoints方法需要id参数')
					return
				}
				let points = lineObj!.getArray('points') as Array<string>
				if (points == null) {
					pluginLog('错误，updatePolylinePoints需要传入points参数')
					return
				}
				let strokeColors = getPolylineStrokeColors(lineObj!)
				let useMultiPolyline = strokeColors != null
				runInMain(() => {
					for (let index = 0; index < this.amapViewDelegate!.polylinesCache.length; index++) {
						let lineInCache = this.amapViewDelegate!.polylinesCache[index]
						let lineIdInCache = lineInCache.get('id') as string
						if (lineIdInCache == id) {
							let polyline = lineInCache.get('polyline') as MAOverlay
							if (polyline instanceof MAMultiPolyline && useMultiPolyline) {
								let multiPolyline = polyline as MAMultiPolyline
								updateMultiPolylineWithLnglatStringArray(polyline = multiPolyline, lnglatString = points, segmentColorCount = strokeColors!.length)
							} else if (polyline instanceof MAPolyline && !useMultiPolyline) {
								let basicPolyline = polyline as MAPolyline
								updatePolylineWithLnglatStringArray(polyline = basicPolyline, lnglatString = points)
							} else {
								pluginLog(`错误，折线${id}已存在且类型不一致，当前不支持用同一个id切换折线类型`)
								return
							}
							lineInCache.set('info', lineObj)
							break
						}
					}
				})
			},
			setMinAndZoomLevel(params : string) {
				let paramsObj = JSON.parseObject(params)
				if (paramsObj == null) {
					pluginLog('错误，setMinAndZoomLevel方法需要min或者max参数')
					return
				}
				let min = paramsObj!.getNumber('min')
				let max = paramsObj!.getNumber('max')
				if (max == null && min == null) {
					pluginLog('错误，setMinAndZoomLevel方法需要min或者max参数');
					return
				}
				pluginLog(`插件层设置允许缩放的范围：${min?.toFloat()}-${max?.toFloat()}`);
				if (min != null) {
					this.$el.minZoomLevel = new CGFloat(min!.toFloat())
				}
				if (max != null) {
					this.$el.maxZoomLevel = new CGFloat(max!.toFloat())
				}
			},
			removeAllMarkers() {
				pluginLog('删除所有marker')
				runInMain(() => {
					this.moveAnimationController?.removeAll()
					this.$el.removeAnnotations(this.$el.annotations)
					while (this.amapViewDelegate!.markersCache.length > 0) {
						this.amapViewDelegate!.markersCache.pop()
					}
				})
			},
			removeSomeMarkers(params : string) {
				let paramsObjArray = JSON.parseArray(params)
				if (paramsObjArray == null) {
					pluginLog('错误，removeMarkers方法需要markers参数')
					return
				}
				pluginLog(`插件层删除marker:${params}`)
				let annosToRemove = new Array<MAAnnotation>()
				for (let i = 0; i < paramsObjArray!.length; i++) {
					let markerIndexToRemove = -1
					let paramsObj = paramsObjArray![i] as UTSJSONObject
					this.amapViewDelegate!.markersCache.some((marker : Map<string, any>, index : number) : boolean => {
						if (marker.get('id') as string == paramsObj.getString('id')) {
							annosToRemove.add(marker.get('annotation') as MAAnnotation)
							markerIndexToRemove = index
							pluginLog(`找到id为${marker.get('id')}的marker，index是:${index}`)
							return true
						} else {
							return false
						}
					})
					pluginLog(`删除index是${markerIndexToRemove}的marker`)
					if (markerIndexToRemove != -1) {
						this.amapViewDelegate!.markersCache.splice(markerIndexToRemove, 1)
					}
					let markerIdToRemove = paramsObj.getString('id')
					if (markerIdToRemove != null) {
						if (this.moveAnimationController != null) {
							this.moveAnimationController!.remove(id = markerIdToRemove!)
						}
						let calloutMarkerIndexToRemove = -1
						this.amapViewDelegate!.markersCache.some((marker : Map<string, any>, index : number) : boolean => {
							if (marker.get('id') as string == `${markerIdToRemove!}_callout`) {
								annosToRemove.add(marker.get('annotation') as MAAnnotation)
								calloutMarkerIndexToRemove = index
								return true
							}
							return false
						})
						if (calloutMarkerIndexToRemove != -1) {
							this.amapViewDelegate!.markersCache.splice(calloutMarkerIndexToRemove, 1)
						}
					}
				}
				this.$el.removeAnnotations(annosToRemove)
			},
			moveMarkerPosition(params : string) {
				let paramsObjArray = JSON.parseArray(params)
				if (paramsObjArray == null) {
					pluginLog('错误，moveMarkerPosition方法需要参数数组')
					return
				}
				pluginLog(`插件层移动marker位置:${params}`)
				runInMain(() => {
					for (let i = 0; i < paramsObjArray!.length; i++) {
						let paramsObj = paramsObjArray![i] as UTSJSONObject
						let id = paramsObj.getString('id')
						let lat = paramsObj.getNumber('lat')
						let lng = paramsObj.getNumber('lng')
						if (id == null) {
							pluginLog('错误，moveMarkerPosition方法需要参数id')
							continue
						}
						if (lat == null || lng == null) {
							pluginLog(`错误，moveMarkerPosition(${id})需要参数lat和lng`)
							continue
						}
						let markerInCache = this.amapViewDelegate!.markersCache.find((marker : Map<string, any>) : boolean => {
							return marker.get('id') as string == id
						})
						if (markerInCache == null) {
							pluginLog(`错误，moveMarkerPosition找不到id为${id}的marker，请先addMarkers`)
							continue
						}
						let annotation = markerInCache!.get('annotation') as MAPointAnnotation
						annotation.coordinate = CLLocationCoordinate2D(latitude = lat.toDouble(), longitude = lng.toDouble())

						let markerInfo = markerInCache!.get('info') as UTSJSONObject
						markerInfo.set('lat', lat)
						markerInfo.set('lng', lng)
						let rotate = paramsObj.getNumber('rotate')
						if (rotate != null) {
							markerInfo.set('rotate', rotate)
							this.refreshMarkerAnnotation(markerInCache!)
						}
					}
				})
			},
			changeMarker(params : string) {
				let paramsObjArray = JSON.parseArray(params)
				if (paramsObjArray == null) {
					pluginLog('错误，changeMarker方法需要参数数组')
					return
				}
				pluginLog(`插件层更新marker:${params}`)
				runInMain(() => {
					for (let i = 0; i < paramsObjArray!.length; i++) {
						let paramsObj = paramsObjArray![i] as UTSJSONObject
						let id = paramsObj.getString('id')
						let lat = paramsObj.getNumber('lat')
						let lng = paramsObj.getNumber('lng')
						if (id == null) {
							pluginLog('错误，changeMarker方法需要参数id')
							continue
						}
						if (lat == null || lng == null) {
							pluginLog(`错误，changeMarker(${id})需要参数lat和lng`)
							continue
						}
						let markerInCache = this.amapViewDelegate!.markersCache.find((marker : Map<string, any>) : boolean => {
							return marker.get('id') as string == id
						})
						if (markerInCache == null) {
							pluginLog(`错误，changeMarker找不到id为${id}的marker，请先addMarkers`)
							continue
						}
						let annotation = markerInCache!.get('annotation') as MAPointAnnotation
						annotation.coordinate = CLLocationCoordinate2D(latitude = lat.toDouble(), longitude = lng.toDouble())
						let markerInfo = markerInCache!.get('info') as UTSJSONObject
						this.applyMarkerInfoPatch(markerInfo, paramsObj)
						let title = markerInfo.getString('title')
						if (title != null) {
							annotation.title = title
						}
						let subtitle = markerInfo.getString('subtitle')
						if (subtitle != null) {
							annotation.subtitle = subtitle
						}
						this.refreshMarkerAnnotation(markerInCache!)
					}
				})
			},
				changeMarkerRotate(params : string) {
				let paramsObjArray = JSON.parseArray(params)
				if (paramsObjArray == null) {
					pluginLog('错误，changeMarkerRotate方法需要参数数组')
					return
				}
				pluginLog(`插件层修改marker旋转角度:${params}`)
				runInMain(() => {
					for (let i = 0; i < paramsObjArray!.length; i++) {
						let paramsObj = paramsObjArray![i] as UTSJSONObject
						let id = paramsObj.getString('id')
						let rotate = paramsObj.getNumber('rotate')
						if (id == null) {
							pluginLog('错误，changeMarkerRotate方法需要参数id')
							continue
						}
						if (rotate == null) {
							pluginLog(`错误，changeMarkerRotate(${id})需要参数rotate`)
							continue
						}
						let markerInCache = this.amapViewDelegate!.markersCache.find((marker : Map<string, any>) : boolean => {
							return marker.get('id') as string == id
						})
						if (markerInCache == null) {
							pluginLog(`错误，changeMarkerRotate找不到id为${id}的marker，请先addMarkers`)
							continue
						}
						let markerInfo = markerInCache!.get('info') as UTSJSONObject
						markerInfo.set('rotate', rotate)
						this.refreshMarkerAnnotation(markerInCache!)
					}
					})
				},
				updateMarkerCalloutContent(params : string) {
					let paramsObjArray = JSON.parseArray(params)
					if (paramsObjArray == null) {
						pluginLog('错误，updateMarkerCalloutContent方法需要参数数组')
						return
					}
					pluginLog(`插件层更新marker气泡内容:${params}`)
					runInMain(() => {
						for (let i = 0; i < paramsObjArray!.length; i++) {
							let paramsObj = paramsObjArray![i] as UTSJSONObject
							let id = paramsObj.getString('id')
							let content = paramsObj.getString('content')
							if (id == null) {
								pluginLog('错误，updateMarkerCalloutContent方法需要参数id')
								continue
							}
							let markerInCache = this.amapViewDelegate!.markersCache.find((marker : Map<string, any>) : boolean => {
								return marker.get('id') as string == id
							})
							if (markerInCache == null) {
								pluginLog(`错误，updateMarkerCalloutContent找不到id为${id}的marker，请先addMarkers`)
								continue
							}
							let markerInfo = markerInCache!.get('info') as UTSJSONObject
							let calloutObj = markerInfo.getJSON('callout')
							if (calloutObj == null) {
								pluginLog(`错误，updateMarkerCalloutContent(${id}) 找不到callout配置`)
								continue
							}
							calloutObj.set('content', content)
							markerInfo.set('callout', calloutObj)
							this.refreshMarkerAnnotation(markerInCache!)
						}
					})
				},
				addMarkers(params : string) {
				let paramsObjArray = JSON.parseArray(params)
				if (paramsObjArray == null) {
					pluginLog('错误，addMarkers方法需要markers参数')
					return
				}
				pluginLog(`插件层添加marker:${params}`)
				let annosToAdd = new Array<MAAnnotation>()
				for (let i = 0; i < paramsObjArray!.length; i++) {
					let paramsObj = paramsObjArray![i] as UTSJSONObject
					if (paramsObj == null) {
						pluginLog('错误，addMarker方法需要marker参数')
						return
					}
					let title = paramsObj.getString('title')
					let subtitle = paramsObj.getString('subtitle')
					let lat = paramsObj.getNumber('lat')
					let lng = paramsObj.getNumber('lng')
					let id = paramsObj.getString('id')
					if (title == null) {
						pluginLog('错误，addMarker方法需要title参数')
						return
					}
					if (lat == null) {
						pluginLog('错误，addMarker方法需要lat参数')
						return
					}
					if (lng == null) {
						pluginLog('错误，addMarker方法需要lng参数')
						return
					}
					if (id == null) {
						pluginLog('错误，addMarker方法需要id参数')
						return
					}
					let pointAnnotation = MAPointAnnotation()
					pointAnnotation.coordinate = CLLocationCoordinate2D(latitude = lat!.toDouble(), longitude = lng!.toDouble()) // 设置经纬度
					pointAnnotation.title = title // 设置标题
					if (subtitle != null) {
						pointAnnotation.subtitle = subtitle // 设置子标题
					}
					let markerInCache = {
						id: id,
						annotation: pointAnnotation,
						info: paramsObj
					}.toMap()
					this.amapViewDelegate!.markersCache.push(markerInCache)
					annosToAdd.push(pointAnnotation)
				}
				runInMain(() => {
					this.$el.addAnnotations(annosToAdd)
				})
			},
			zoomTo(params : string) {
				let paramsObj = JSON.parseObject(params)
				if (paramsObj == null) {
					pluginLog('错误，zoomTo方法需要zoomLevel参数')
					return
				}
				let zoomLevel = paramsObj!.getNumber('zoomLevel')
				if (zoomLevel == null) {
					pluginLog('错误，zoomTo方法需要zoomLevel参数')
					return
				}
				pluginLog(`插件层收到缩放设置:${zoomLevel!.toDouble()}`);
				this.$el.zoomLevel = zoomLevel!.toDouble()
			},
			moveTo(params : string) {
				let point = JSON.parseObject(params)
				if (point == null) {
					pluginLog('错误，moveTo方法需要参数')
					return
				}
				let lat = point!.getNumber('lat')
				let lng = point!.getNumber('lng')
				let animate = point!.getBoolean('animate')
				if (lng == null) {
					pluginLog('错误，moveTo方法需要lng参数')
					return
				}
				if (lat == null) {
					pluginLog('错误，moveTo方法需要lat参数')
					return
				}
				pluginLog(`插件层移动地图到: ${JSON.stringify(point)}`)
				// 假设mapView是您的MAMapView实例
				let newCenter = CLLocationCoordinate2D(latitude = lat!.toDouble(), longitude = lng!.toDouble())
				if (animate == null || animate == false) {
					this.$el.centerCoordinate = newCenter
				} else {
					this.$el.setCenter(newCenter, animated = true)
				}
			},
			getCameraInfo() : UTSJSONObject {
				let center = this.$el.centerCoordinate
				let res = {
					'lon': center.longitude,
					'lat': center.latitude,
					'zoom': this.$el.zoomLevel,
					'rotation': this.$el.rotationDegree,
				}
				pluginLog(`插件层获取地图当前视角信息:${JSON.stringify(res)}`);
				return res
			},
			getLngLatByScreenPoint(params : string) {
				pluginLog(`getLngLatByScreenPoint 调用`)
				if (params == null) {
					pluginLog('错误，getLngLatByScreenPoint方法需要参数')
					return
				}
				let paramsObjList = JSON.parseArray(params)
				if (paramsObjList == null) {
					pluginLog('错误，getLngLatByScreenPoint方法需要传入一个数组参数')
					return
				}
				for (let index = 0; index < paramsObjList.length; index++) {
					let paramsObj = paramsObjList[index] as UTSJSONObject
					if (paramsObj == null) {
						pluginLog('错误，getLngLatByScreenPoint方法入参错误')
						return
					}
					if (paramsObj['x'] == null || paramsObj['y'] == null) {
						pluginLog('错误，getLngLatByScreenPoint方法需要参数x和y')
						return
					}
					let x = paramsObj.getNumber('x')!.toDouble()
					let y = paramsObj.getNumber('y')!.toDouble()
					let screenPoint = CGPoint(x = CGFloat(x), y = CGFloat(y))
					let coordinate = this.$el.convert(screenPoint, toCoordinateFrom = this.$el)
					paramsObj.set('lat', coordinate.latitude)
					paramsObj.set('lng', coordinate.longitude)
				}
				let res = JSON.stringify(paramsObjList)
				let args = new Map<string, any>()
				args['detail'] = res
				this.$emit("latLngByscreenPointRes", args)
			},
			getScreenPointByLngLat(params : string) {
				pluginLog(`getScreenPointByLngLat 调用`)
				if (params == null) {
					pluginLog('错误，getScreenPointByLngLat方法需要参数')
					return
				}
				let paramsObjList = JSON.parseArray(params)
				if (paramsObjList == null) {
					pluginLog('错误，getScreenPointByLngLat方法需要传入一个数组参数')
					return
				}
				for (let index = 0; index < paramsObjList.length; index++) {
					let paramsObj = paramsObjList[index] as UTSJSONObject
					if (paramsObj == null) {
						pluginLog('错误，getScreenPointByLngLat方法入参错误')
						return
					}
					if (paramsObj['lat'] == null || paramsObj['lng'] == null) {
						pluginLog('错误，getScreenPointByLngLat方法需要参数lat和lng')
						return
					}
					let lat = paramsObj.getNumber('lat')!.toDouble()
					let lng = paramsObj.getNumber('lng')!.toDouble()
					let coordinate = CLLocationCoordinate2D(latitude = lat, longitude = lng)
					let point = this.$el.convert(coordinate, toPointTo = this.$el)
					paramsObj.set('x', point.x)
					paramsObj.set('y', point.y)
				}
				let res = JSON.stringify(paramsObjList)
				let args = new Map<string, any>()
				args['detail'] = res
				this.$emit("screenPointByLngLatRes", args)
			},
			enableRotateGesture(enable : boolean) {
				pluginLog(`设置是否开启旋转手势：${enable}`)
				this.$el.isRotateEnabled = enable
			},
			enableTiltGesture(enable : boolean) {
				pluginLog(`设置是否开启倾斜手势：${enable}`)
				this.$el.isRotateCameraEnabled = enable
			},
			enableScrollGesture(enable : boolean) {
				pluginLog(`设置是否开启拖拽手势：${enable}`)
				this.$el.isScrollEnabled = enable
			},
			enableZoomGesture(enable : boolean) {
				pluginLog(`设置是否开启缩放手势：${enable}`)
				this.$el.isZoomEnabled = enable
			},
			showZoomBtn(show : boolean) {
				pluginLog(`(iOS不支持)设置是否展示高德自带的缩放按钮：${show}`)
			},
			showCompassBtn(show : boolean) {
				pluginLog(`设置是否展示指南针按钮：${show}`)
				this.$el.showsCompass = show
			},
			showMyLocationBtn(show : boolean) {
				pluginLog(`(iOS不支持)设置是否展示高德自带的归位按钮：${show}`)
			},
			showMyLocation(params : string) {
				pluginLog(`设置是否展示自身位置：${params}`)
				let params = JSON.parseObject(params)
				if (params == null) {
					pluginLog('错误，showMyLocation方法需要参数')
					return
				}
					let show = params!.getBoolean('show')
					if (show == null) {
						pluginLog('错误，showMyLocation方法需要参数show')
						return
					}
					let updatingMapCenter = params!.getBoolean('updatingMapCenter')
					let showValue = show! == true
					let followMap = updatingMapCenter == true
					this.myLocationMarkerVisible = showValue
					this.$el.showsUserLocation = showValue
					this.applyMyLocationTrackingMode(showValue, followMap)
					this.applyBuiltInMyLocationRepresentation()
					if (showValue != true) {
						this.removeMyLocationMarker()
					}
				},
			showTraffic(show : boolean) {
				pluginLog(`设置是否展示路况信息：${show}`)
				this.$el.isShowTraffic = show
			},
			// 控制底图文字标注（含 POI 名称等），对应 MAMapView.showsLabels
			showMapPoi(show : boolean) {
				pluginLog(`设置是否展示地图POI标注：${show}`)
				this.$el.isShowsLabels = show
			},


		},


		/**
		 * 组件被创建，组件第一个生命周期，
		 * 在内存中被占用的时候被调用，开发者可以在这里执行一些需要提前执行的初始化逻辑
		 * [可选实现]
		 */
		created() {

		},
		/**
		 * 对应平台的view载体即将被创建，对应前端beforeMount
		 * [可选实现]
		 */
		NVBeforeLoad() {

		},
		/**
		 * 创建原生View，必须定义返回值类型
		 * 开发者需要重点实现这个函数，声明原生组件被创建出来的过程，以及最终生成的原生组件类型
		 * [必须实现]
		 */
		NVLoad() : MAMapView {
			//必须实现
			let mapView = new MAMapView()
			this.amapViewDelegate = new PowAMapViewDelegate(this, (lat : number, lng : number, rotate : number) => {
				this.syncMyLocationMarker(lat, lng, rotate)
			})
			mapView.delegate = this.amapViewDelegate
			this.tiandituController = new PowTiandituController()
			this.tiandituController!.attachMapView(mapView = mapView)
			this.applyInitLocationToMap(mapView, this.initlocation)
			this.updateTiandituOverlay()
			return mapView
		},

		/**
		 * 原生View已创建
		 * [可选实现]
		 */
		NVLoaded() {
			this.updateTiandituOverlay()
		},
		/**
		 * 原生View布局完成
		 * [可选实现]
		 */
		NVLayouted() {
			this.updateTiandituOverlay()
		},
		/**
		 * 原生View将释放
		 * [可选实现]
		 */
		NVBeforeUnload() {
			pluginLog('地图即将释放')
			this.removeAllMarkers()
			this.removeAllMassPoints()
			for (let index = 0; index < this.tileOverlayCache.length; index++) {
				let tileOverlayInCache = this.tileOverlayCache[index]
				this.$el.remove(tileOverlayInCache.get('overlay') as MATileOverlay)
			}
			this.tileOverlayCache.splice(0, this.tileOverlayCache.length)
			this.removeAllPolylines()
			this.removeAllCircles()
			this.removeAllPolygons()
			this.$el.removeFromSuperview()
			this.$el.delegate = null
			this.tiandituController?.clear()
			this.tiandituController = null
			this.moveAnimationController?.removeAll()
			this.moveAnimationController = null
			this.amapViewDelegate = null
		},
		/**
		 * 原生View已释放，这里可以做释放View之后的操作
		 * [可选实现]
		 */
		NVUnloaded() {
			UTSiOS.destroyInstance(this.$el)
			pluginLog(`amapall 已销毁`);
		},
		/**
		 * 组件销毁
		 * [可选实现]
		 */
		unmounted() {
		}

		/**
		 * 更多组件开发的信息详见：https://uniapp.dcloud.net.cn/plugin/uts-component.html
		 */
	}

	function imageFromUrlOrBase64(icon : string | null, iconBase64String : string | null, cb : (image : UIImage | null) => void) {
		let iconBase64Image : UIImage | null = null
		if (iconBase64String != null) {
			iconBase64Image = PowUtsJJ.convertBase64ToImage(base64String = iconBase64String!)
			if (iconBase64Image != null) {
				pluginLog(`[mass-ios] imageFromUrlOrBase64 use base64 success`)
				runInMain(() => {
					cb(iconBase64Image!)
				})
				return
			}
		}
		if (icon != null) {
			let localPath = icon!.replace('file://', '')
			if (FileManager.default.fileExists(atPath = localPath)) {
				let localImage = UIImage(contentsOfFile = localPath)
				pluginLog(`[mass-ios] imageFromUrlOrBase64 use local path=${localPath} success=${localImage != null}`)
				runInMain(() => {
					cb(localImage)
				})
				return
			}
		}
		pluginLog('base64图片为空，尝试加载网络图');
		if (icon == null || icon!.startsWith('http') == false) {
			pluginLog(`icon:${icon}, 不是http开头，使用默认扎针`)
			icon = 'https://a.amap.com/jsapi_demos/static/demo-center/icons/poi-marker-default.png'
		}
		// 硬盘缓存图片，网络加载图片
		let paths = FileManager.default.urls(for = FileManager.SearchPathDirectory.cachesDirectory, in = FileManager.SearchPathDomainMask.userDomainMask)
		let cacheDirectory = paths[0].appendingPathComponent('powcache')
		let cacheDirPath = cacheDirectory.absoluteString.replace('file://', '')
		if (!FileManager.default.fileExists(atPath = cacheDirPath)) {
			pluginLog(`图片缓存目录${cacheDirPath}不存在`)
			UTSiOS.try(FileManager.default.createDirectory(atPath = cacheDirPath, withIntermediateDirectories = true), "?")
			pluginLog(`创建图片缓存目录${cacheDirPath}成功`)
		} else {
			pluginLog(`图片缓存目录${cacheDirPath}已存在`)
		}

		let iconURL = URL(string = icon!)
		pluginLog('iconURL：', iconURL)
		let cacheImageURL = cacheDirectory.appendingPathComponent(icon!.powmd5)
		let cacheImagePath = cacheImageURL.absoluteString.replace('file://', '')
		if (FileManager.default.fileExists(atPath = cacheImagePath)) {
			pluginLog(`${icon}, 缓存图片存在`)
			let cachedImage = UIImage(contentsOfFile = cacheImagePath)
			if (cachedImage != nil) {
				pluginLog(`${icon},缓存图片加载成功`)
				runInMain(() => {
					cb(cachedImage!)
				})
			} else {
				pluginLog(`${icon}, 缓存图片存在，但是转成UIImage失败`);
				runInMain(() => {
					cb(null)
				})
			}
		} else {
			pluginLog(`${icon}, 缓存图片不存在`)
			let task = URLSession.shared.dataTask(with = iconURL!, completionHandler = (data, response, error) => {
				if (error != nil) {
					pluginLog(`${icon}, 网络加载图片失败`)
					runInMain(() => {
						cb(null)
					})
					return
				}
				if (data != nil) {
					runInMain(() => {
						let image = UIImage(data = data!)
						if (image != nil) {
							pluginLog(`${icon} 网络加载图片成功`)
							let imageData = image!.pngData()
							if (imageData != nil) {
								let imageDataSure = imageData as Data
								UTSiOS.try(imageDataSure.write(to = cacheImageURL), "?")
								pluginLog(`${icon} 图片缓存成功`)
								runInMain(() => {
									cb(image!)
								})
							} else {
								pluginLog(`${icon} 图片缓存UIImagePNGRepresentation失败`)
								runInMain(() => {
									cb(null)
								})
							}
						} else {
							pluginLog(`${icon} 网络加载图片返回data，但是生成UIImage失败`)
							runInMain(() => {
								cb(null)
							})
						}
					})
				} else {
					pluginLog(`${icon} 网络加载图片返回data为空`)
					runInMain(() => {
						cb(null)
					})
				}
			})
			task.resume()
		}
	}
	function calloutIconImageFromUrl(iconUrl : string | null, cb : (image : UIImage | null) => void) {
		if (iconUrl == null || iconUrl!.length == 0) {
			runInMain(() => {
				cb(null)
			})
			return
		}
		if (iconUrl!.startsWith('http')) {
			imageFromUrlOrBase64(iconUrl, null, cb)
			return
		}
		let localPath = iconUrl!.replace('file://', '')
		if (FileManager.default.fileExists(atPath = localPath)) {
			let localImage = UIImage(contentsOfFile = localPath)
			runInMain(() => {
				cb(localImage)
			})
			return
		}
		let base64Image = PowUtsJJ.convertBase64ToImage(base64String = iconUrl!)
		runInMain(() => {
			cb(base64Image)
		})
	}
	function runInMain(codes : () => void) {
		if (codes != null) {
			DispatchQueue.main.async(execute = codes)
		}
	}

	function parseColorForOverlay(colorString : string) : UIColor {
		let normalizedColor = colorString.trim()
		let nativeColor = PowUtsJJ.colorFromHexString(hexString = normalizedColor)
		if (nativeColor != null) {
			return nativeColor!
		}
		return UTSiOS.colorWithString(normalizedColor)
	}

	function resizeImage(originImage : UIImage, newWidth : number, newHeight : number) : UIImage {
		// newWidth/newHeight 是像素值，需要转换为 points
		let scale = UIScreen.main.scale
		let widthInPoints = CGFloat(newWidth.toDouble() / scale)
		let heightInPoints = CGFloat(newHeight.toDouble() / scale)
		let newSize = new CGSize(width = widthInPoints, height = heightInPoints)

		// 使用带 format 的 renderer 确保高质量渲染
		let format = UIGraphicsImageRendererFormat()
		format.scale = scale  // 使用屏幕 scale 确保清晰度
		let renderer = new UIGraphicsImageRenderer(size = newSize, format = format)
		return renderer.image(actions = (ctx => {
			// 设置高质量插值
			ctx.cgContext.interpolationQuality = CGInterpolationQuality.high
			originImage.draw(in = CGRect(origin = CGPointZero, size = newSize))
		}))
	}

	function rotateImage(image : UIImage, degrees : Float) : UIImage {
		let radians = CGFloat(degrees * Float.pi / 180.0)
		var rotatedSize = image.size
		if (degrees == 90.0 || degrees == -90.0 || degrees == 270.0 || degrees == -270.0) {
			rotatedSize = CGSize(width = image.size.height, height = image.size.width)
		}
		let renderer = UIGraphicsImageRenderer(size = rotatedSize)
		return renderer.image(actions = (ctx => {
			ctx.cgContext.translateBy(x = rotatedSize.width / 2, y = rotatedSize.height / 2)
			ctx.cgContext.rotate(by = radians)
			image.draw(in = CGRect(x = -image.size.width / 2, y = -image.size.height / 2, width = image.size.width, height = image.size.height))
		}))
	}

	function transparentImage() : UIImage {
		let renderer = UIGraphicsImageRenderer(size = CGSize(width = 1, height = 1))
		return renderer.image(actions = (_ => {
		}))
	}

	// 给图片添加圆角
	function roundedImage(image : UIImage, radius : number) : UIImage {
		let scale = UIScreen.main.scale
		// radius 是像素值，转换为 points
		let radiusCGFloat = CGFloat(radius.toDouble() / scale)
		let size = image.size

		// 使用带 format 的 renderer 确保高质量渲染
		let format = UIGraphicsImageRendererFormat()
		format.scale = scale
		let renderer = UIGraphicsImageRenderer(size = size, format = format)
		return renderer.image(actions = (ctx => {
			let rect = CGRect(origin = CGPointZero, size = size)
			let path = UIBezierPath(roundedRect = rect, cornerRadius = radiusCGFloat)
			path.addClip()
			image.draw(in = rect)
		}))
	}

	/**
	 * 定义按钮点击后触发回调的类
	 * [可选实现]
	 */
	class PowAMapViewDelegate implements MAMapViewDelegate, MAMultiPointOverlayRendererDelegate {
		/**
		 * 如果需要在回调类或者代理类中对组件进行操作，比如调用组件方法，发送事件等，需要在该类中持有组件对应的原生类的对象。
		 * 组件原生类的基类为 UTSComponent，该类是一个泛型类，需要接收一个类型变量，该类型变量就是原生组件的类型。
		 */
		private component : UTSComponent<MAMapView>
		private onMyLocationUpdate : ((lat : number, lng : number, rotate : number) => void) | null
		public markersCache : Array<Map<string, any>>
		public massPointsCache : Array<Map<string, any>>
		public polylinesCache : Array<Map<string, any>>
		public circlesCache : Array<Map<string, any>>
		public polygonsCache : Array<Map<string, any>>
		
		constructor(component : UTSComponent<MAMapView>, onMyLocationUpdate : ((lat : number, lng : number, rotate : number) => void) | null = null) {
			this.component = component
			this.onMyLocationUpdate = onMyLocationUpdate
			this.markersCache = [] as Array<Map<string, any>>
			this.massPointsCache = [] as Array<Map<string, any>>
			this.polylinesCache = [] as Array<Map<string, any>>
			this.circlesCache = [] as Array<Map<string, any>>
			this.polygonsCache = [] as Array<Map<string, any>>
			super.init()
		}



		annotationEquals(anno1 : MAAnnotation, anno2 : MAAnnotation) : boolean {
			if (anno1.coordinate.longitude == anno2.coordinate.longitude && anno1.coordinate.latitude == anno2.coordinate.latitude) {
				return true
			} else {
				return false
			}
		}
		
		mapView(@argumentLabel("_") mapView : MAMapView, @argumentLabel("annotationView") view : MAAnnotationView , @argumentLabel("didChange") newState: MAAnnotationViewDragState, @argumentLabel("fromOldState") oldState: MAAnnotationViewDragState) {
			
			let dragState = 'start'
			if (newState == MAAnnotationViewDragState.dragging){
				dragState = 'dragging'
			}else if (newState == MAAnnotationViewDragState.ending){
				dragState = 'end'
			}else if (newState != MAAnnotationViewDragState.starting){
				return
			}
			let lat = view.annotation.coordinate.latitude
			let lon = view.annotation.coordinate.longitude
			// pluginLog(`marker 被拖动，newState：${newState} , dragState:${dragState}，lat:${lat}, lon${lon}`)
			for (let index = 0; index < this.markersCache.length; index++) {
				let markerInCache = this.markersCache[index]
				let annoExsists = markerInCache['annotation'] as MAAnnotation
				let markerInfo = markerInCache['info'] as UTSJSONObject
				if (annoExsists === view.annotation) {
					let dragInfo = {
						dragState,
						lat,
						lon,
						id: markerInfo['id']!
					}
					let clickInfo = new Map<string, any>()
					clickInfo['detail'] = JSON.stringify(dragInfo)
					this.component.$emit("markerDrag", clickInfo)
					break
				}
			}
		}

		distanceMeters(lat1 : number, lng1 : number, lat2 : number, lng2 : number) : number {
			let earthRadius = 6371000.0
			let dLat = (lat2 - lat1) * Math.PI / 180.0
			let dLng = (lng2 - lng1) * Math.PI / 180.0
			let rLat1 = lat1 * Math.PI / 180.0
			let rLat2 = lat2 * Math.PI / 180.0
			let v = Math.sin(dLat / 2.0) * Math.sin(dLat / 2.0) + Math.cos(rLat1) * Math.cos(rLat2) * Math.sin(dLng / 2.0) * Math.sin(dLng / 2.0)
			return earthRadius * 2.0 * Math.atan2(Math.sqrt(v), Math.sqrt(1.0 - v))
		}

		pointInPolygon(lat : number, lng : number, points : Array<string>) : boolean {
			let inside = false
			for (let i = 0; i < points.length; i++) {
				let j = points.length - 1
				if (i > 0) {
					j = (i - 1).toInt()
				}
				let pi = points[i].split(',')
				let pj = points[j].split(',')
				let piLng = parseFloat(pi[0])
				let piLat = parseFloat(pi[1])
				let pjLng = parseFloat(pj[0])
				let pjLat = parseFloat(pj[1])
				let intersects = ((piLat > lat) != (pjLat > lat)) && (lng < (pjLng - piLng) * (lat - piLat) / (pjLat - piLat) + piLng)
				if (intersects) {
					inside = !inside
				}
			}
			return inside
		}

		emitOverlayClick(type : string, overlayInCache : Map<string, any>, coordinate : CLLocationCoordinate2D) {
			let detail = {
				type,
				id: overlayInCache.get('id') as string,
				lat: coordinate.latitude,
				lng: coordinate.longitude,
				info: overlayInCache.get('info') as UTSJSONObject
			}
			let args = new Map<string, any>()
			args['detail'] = JSON.stringify(detail)
			this.component.$emit('overlayClick', args)
		}

		mapView(@argumentLabel("_") mapView : MAMapView, @argumentLabel("didUpdate") userLocation : MAUserLocation, @argumentLabel("updatingLocation") updatingLocation : Bool) {
			if (updatingLocation != true) {
				return
			}
			if (this.onMyLocationUpdate == null) {
				return
			}
			let lat = parseFloat(`${userLocation.coordinate.latitude}`)
			let lng = parseFloat(`${userLocation.coordinate.longitude}`)
			let locationHeading = userLocation.heading
			let useHeading : number = 0
			if (locationHeading != nil) {
				let trueHeading = locationHeading!.trueHeading
				if (trueHeading >= 0) {
					useHeading = parseFloat(`${trueHeading}`)
				} else {
					let magneticHeading = locationHeading!.magneticHeading
					if (magneticHeading >= 0) {
						useHeading = parseFloat(`${magneticHeading}`)
					}
				}
			}
			runInMain(() => {
				this.onMyLocationUpdate!(lat, lng, useHeading)
			})
		}
		
		mapView(@argumentLabel("_") mapView : MAMapView, @argumentLabel("didSelect") view : MAAnnotationView) {
			pluginLog('marker被选中了')
			if (view.annotation instanceof MAPointAnnotation) {
				for (let index = 0; index < this.markersCache.length; index++) {
					let markerInCache = this.markersCache[index]
					let annoExsists = markerInCache['annotation'] as MAAnnotation
					let markerInfo = markerInCache['info'] as UTSJSONObject
					if (annoExsists === view.annotation) {
						let clickInfo = new Map<string, any>()
						clickInfo['clickType'] = 'select'
						clickInfo['detail'] = JSON.stringify(markerInfo)
						this.component.$emit("markerClick", clickInfo)
						break
					}
				}
			}
		}
		// mapView(@argumentLabel("_") mapView : MAMapView, @argumentLabel("didDeselect") view : MAAnnotationView) {
		// 	pluginLog('marker被取消选中了')
		// 	if(view.annotation instanceof MAPointAnnotation){
		// 		for (let index = 0; index < markersCache.length; index++) {
		// 			let markerInCache = markersCache[index]
		// 			let annoExsists = markerInCache['annotation'] as MAAnnotation
		// 			let markerInfo = markerInCache['info'] as UTSJSONObject
		// 			if(annoExsists === view.annotation){
		// 				let clickInfo = new Map<string,any>()
		// 				clickInfo['detail'] = JSON.stringify(markerInfo)
		// 				this.component.$emit("markerDeselect", clickInfo)
		// 				break
		// 			}
		// 		}
		// 	}
		// }

		mapView(@argumentLabel("_") mapView : MAMapView, @argumentLabel("rendererFor") overlay : MAOverlay) : MAOverlayRenderer | null {
			let scale = UIScreen.main.scale
			if (overlay instanceof MAMultiPointOverlay) {
				pluginLog(`[mass-ios] rendererFor multiPoint cacheCount=${this.massPointsCache.length}`)
				let multiPointRenderer = MAMultiPointOverlayRenderer(multiPointOverlay = overlay as MAMultiPointOverlay)!
				multiPointRenderer.delegate = this
				for (let index = 0; index < this.massPointsCache.length; index++) {
					let overlayInCache = this.massPointsCache[index]
					let overlayExsists = overlayInCache['overlay'] as MAOverlay
					let overlayInfo = overlayInCache['info'] as UTSJSONObject
					if (overlay === overlayExsists) {
						pluginLog(`[mass-ios] renderer matched overlay id=${overlayInCache.get('id') as string} rotate=${overlayInfo.getNumber('rotate')} icon=${overlayInfo.getString('icon')} iconBase64=${overlayInfo.getString('iconBase64') != null}`)
						multiPointRenderer.anchor = getMassPointAnchor(overlayInfo.getString('anchor'))
						let icon = overlayInfo.getString('icon')
						let iconBase64String = overlayInfo.getString('iconBase64')
						let applyIcon = (sourceImage : UIImage | null) => {
							if (sourceImage == null) {
								pluginLog(`[mass-ios] applyIcon skipped because sourceImage is null id=${overlayInCache.get('id') as string}`)
								return
							}
							var processedImage = sourceImage!
							let iconWidth = overlayInfo.getNumber('iconWidth')
							let iconHeight = overlayInfo.getNumber('iconHeight')
							if (iconWidth != null && iconHeight != null) {
								processedImage = resizeImage(processedImage, iconWidth!, iconHeight!)
							}
							let rotate = overlayInfo.getNumber('rotate')
							if (rotate != null) {
								processedImage = rotateImage(processedImage, rotate!.toFloat())
							}
							multiPointRenderer.icon = processedImage
							multiPointRenderer.pointSize = processedImage.size
							pluginLog(`[mass-ios] applyIcon success id=${overlayInCache.get('id') as string} size=${processedImage.size.width}x${processedImage.size.height}`)
						}
						if (iconBase64String != null) {
							applyIcon(PowUtsJJ.convertBase64ToImage(base64String = iconBase64String!))
						} else if (icon != null) {
							let localPath = icon!.replace('file://', '')
							pluginLog(`[mass-ios] renderer icon path raw=${icon} local=${localPath} exists=${FileManager.default.fileExists(atPath = localPath)}`)
							if (FileManager.default.fileExists(atPath = localPath)) {
								applyIcon(UIImage(contentsOfFile = localPath))
							} else {
								imageFromUrlOrBase64(icon, null, (downloadImage : UIImage | null) => {
									runInMain(() => {
										applyIcon(downloadImage)
									})
								})
							}
						} else {
							pluginLog(`[mass-ios] renderer has no icon and no base64 id=${overlayInCache.get('id') as string}`)
						}
						break
					}
				}
				return multiPointRenderer
			}
			else if (overlay instanceof MAMultiPolyline) {
				let polylineRenderer = MAMultiColoredPolylineRenderer(multiPolyline = overlay as MAMultiPolyline)!
				for (let index = 0; index < this.polylinesCache.length; index++) {
					let polylineInCache = this.polylinesCache[index]
					let polylineExsists = polylineInCache['polyline'] as MAOverlay
					let polylineInfo = polylineInCache['info'] as UTSJSONObject
					let polylineId = polylineInCache['id'] as string
					if (overlay === polylineExsists) {
						pluginLog(`lineID:${polylineId}, 设置彩色线的参数`)
						let lineWidth = polylineInfo.getNumber('width')
						if (lineWidth != null) {
							polylineRenderer.lineWidth = lineWidth!.toDouble() / scale
						}
						let strokeColors = getPolylineStrokeColors(polylineInfo)
						if (strokeColors != null) {
							polylineRenderer.strokeColors = strokeColors
						}
						let useGradient = polylineInfo.getBoolean('useGradient')
						if (useGradient != null) {
							polylineRenderer.isGradient = useGradient!
						}
						let lineCapType = parsePolylineLineCapType(polylineInfo.getString('lineCapType'))
						if (lineCapType != null) {
							polylineRenderer.lineCapType = lineCapType!
						}
						let lineJoinType = parsePolylineLineJoinType(polylineInfo.getString('lineJoinType'))
						if (lineJoinType != null) {
							polylineRenderer.lineJoinType = lineJoinType!
						}
						let isDottedLine = polylineInfo.getBoolean('isDottedLine')
						if (isDottedLine != null && isDottedLine == true) {
							polylineRenderer.lineDashType = kMALineDashTypeSquare
						} else {
							polylineRenderer.lineDashType = kMALineDashTypeNone
						}
						break
					}
				}
				return polylineRenderer
			}
			else if (overlay instanceof MAPolyline) {
				let polylineRenderer = MAPolylineRenderer(overlay = overlay)!
				for (let index = 0; index < this.polylinesCache.length; index++) {
					let polylineInCache = this.polylinesCache[index]
					let polylineExsists = polylineInCache['polyline'] as MAOverlay
					let polylineInfo = polylineInCache['info'] as UTSJSONObject
					let polylineId = polylineInCache['id'] as string
					if (overlay === polylineExsists) {
						pluginLog(`lineID:${polylineId}, 设置线的参数`);
						let lineWidth = polylineInfo.getNumber('width')
						if (lineWidth != null) {
							polylineRenderer.lineWidth = lineWidth!.toDouble() / scale
						}
						let lineColor = polylineInfo.getString('color')
						if (lineColor != null) {
							polylineRenderer.strokeColor = parseColorForOverlay(lineColor!)
						}
						let lineCapType = parsePolylineLineCapType(polylineInfo.getString('lineCapType'))
						if (lineCapType != null) {
							polylineRenderer.lineCapType = lineCapType!
						}
						let lineJoinType = parsePolylineLineJoinType(polylineInfo.getString('lineJoinType'))
						if (lineJoinType != null) {
							polylineRenderer.lineJoinType = lineJoinType!
						}
						let isDottedLine = polylineInfo.getBoolean('isDottedLine')
						if (isDottedLine != null && isDottedLine == true) {
							polylineRenderer.lineDashType = kMALineDashTypeSquare
						} else {
							polylineRenderer.lineDashType = kMALineDashTypeNone
						}
						let customTexture = polylineInfo.getString('texture')
						if (customTexture != null) {
							let textureImage = PowUtsJJ.convertBase64ToImage(base64String = customTexture!)
							if (textureImage != null) {
								polylineRenderer.strokeImage = textureImage!
							}
						}
						break
					}
				}
				return polylineRenderer
			}
			else if (overlay instanceof MACircle) {
				let circleRenderer = new MACircleRenderer(circle = overlay as MACircle)!
				for (let index = 0; index < this.circlesCache.length; index++) {
					let circleInCache = this.circlesCache[index]
					let circleExsists = circleInCache['circle'] as MACircle
					let circleInfo = circleInCache['info'] as UTSJSONObject
					let circleId = circleInCache['id'] as string
					if (overlay === circleExsists) {
						pluginLog(`circleID:${circleId},设置圆形的参数`)
						let lineWidth = circleInfo.getNumber('lineWidth')
						if (lineWidth != null) {
							circleRenderer.lineWidth = lineWidth!.toDouble() / scale
						} else {
							circleRenderer.lineWidth = CGFloat(5.0 / scale)
						}
						let strokeColor = circleInfo.getString('strokeColor')
						if (strokeColor != null) {
							circleRenderer.strokeColor = parseColorForOverlay(strokeColor!)
						}
						let fillColor = circleInfo.getString('fillColor')
						if (fillColor != null) {
							circleRenderer.fillColor = parseColorForOverlay(fillColor!)
						}
						break
					}
				}
				return circleRenderer
			}
			else if (overlay instanceof MAPolygon) {
				let polygonRenderer = new MAPolygonRenderer(polygon = overlay as MAPolygon)!
				for (let index = 0; index < this.polygonsCache.length; index++) {
					let polygonInCache = this.polygonsCache[index]
					let polygonExsists = polygonInCache['polygon'] as MAPolygon
					let polygonInfo = polygonInCache['info'] as UTSJSONObject
					let polygonId = polygonInCache['id'] as string
					if (overlay === polygonExsists) {
						pluginLog(`polygonID:${polygonId},设置多边形的参数`)
						let lineWidth = polygonInfo.getNumber('lineWidth')
						if (lineWidth != null) {
							polygonRenderer.lineWidth = lineWidth!.toDouble() / scale
						} else {
							polygonRenderer.lineWidth = CGFloat(5.0 / scale)
						}
						let strokeColor = polygonInfo.getString('strokeColor')
						if (strokeColor != null) {
							polygonRenderer.strokeColor = parseColorForOverlay(strokeColor!)
						}
						let fillColor = polygonInfo.getString('fillColor')
						if (fillColor != null) {
							polygonRenderer.fillColor = parseColorForOverlay(fillColor!)
						}
						break
					}
				}
				return polygonRenderer
			}else if (overlay instanceof MATileOverlay){
				let tileRenderer = new MATileOverlayRenderer(tileOverlay = overlay as MATileOverlay)!
				return tileRenderer
			}
			return null
		}

		multiPointOverlayRenderer(@argumentLabel("_") renderer : MAMultiPointOverlayRenderer, @argumentLabel("didItemTapped") item : MAMultiPointItem) {
			pluginLog(`[mass-ios] didItemTapped id=${item.customID} title=${item.title}`)
			let detail = {
				id: item.customID,
				title: item.title,
				subtitle: item.subtitle,
				lat: item.coordinate.latitude,
				lng: item.coordinate.longitude
			}
			let args = new Map<string, any>()
			args['detail'] = JSON.stringify(detail)
			this.component.$emit('massPointClick', args)
		}

		mapView(@argumentLabel("_") mapView : MAMapView, @argumentLabel("viewFor") annotation : MAAnnotation) : MAAnnotationView | null {
			if (annotation instanceof MAPointAnnotation || annotation instanceof MAAnimatedAnnotation) {
				pluginLog(`markers:${this.markersCache.length}`);
				for (let index = 0; index < this.markersCache.length; index++) {
					let markerInCache = this.markersCache[index]
					let annoExsists = markerInCache['annotation'] as MAAnnotation
					let markerInfo = markerInCache['info'] as UTSJSONObject
					let moveIconOnly = markerInfo.getBoolean('_moveIconOnly') == true
					let moveCalloutOnly = markerInfo.getBoolean('_moveCalloutOnly') == true
					let icon = markerInfo.getString('icon')
					let iconBase64String = markerInfo.getString('iconBase64')
					let iconBase64Image : UIImage | null = null
					if (iconBase64String != null) {
						iconBase64Image = PowUtsJJ.convertBase64ToImage(base64String = iconBase64String!)
					}
					if (icon == null || (icon!.startsWith('http') == false && FileManager.default.fileExists(atPath = icon!) == false)) {
						pluginLog(`markerid:${markerInCache['id']},icon参数不是http开头且本地文件不存在，使用默认扎针`)
						icon = 'https://a.amap.com/jsapi_demos/static/demo-center/icons/poi-marker-default.png'
					}
					if (annotation === annoExsists) {
						pluginLog(`在this.markersCache找到了相同的anno`)
						const reuseID = moveCalloutOnly == true ? 'MAPointAnnotationMoveCallout' : (moveIconOnly == true ? 'MAPointAnnotationMoveIcon' : 'MAPointAnnotation')
						let annoView = mapView.dequeueReusableAnnotationView(withIdentifier = reuseID)
						if (annoView == null) {
							annoView = MAAnnotationView(annotation = annotation, reuseIdentifier = reuseID)
						} else {
							annoView!.annotation = annotation
						}
						annoView!.image = nil
						annoView!.centerOffset = CGPoint(x = CGFloat(0), y = CGFloat(0))
						annoView!.transform = CGAffineTransform(rotationAngle = CGFloat(0))
						let iconWidth = markerInfo.getNumber('iconWidth')
						let iconHeight = markerInfo.getNumber('iconHeight')
						let draggable = markerInfo.getBoolean('draggable')
						if (draggable != null && draggable == true){
							annoView!.isDraggable = true
							pluginLog(`这个 marker 能拖动：${markerInCache['id']}`);
						}else{
							annoView!.isDraggable = false
							pluginLog(`这个 marker 不能拖动：${markerInCache['id']}`);
						}

						// 硬盘缓存图片，网络加载图片
						let paths = FileManager.default.urls(for = FileManager.SearchPathDirectory.cachesDirectory, in = FileManager.SearchPathDomainMask.userDomainMask)
						let cacheDirectory = paths[0].appendingPathComponent('powcache')
						let cacheDirPath = cacheDirectory.absoluteString.replace('file://', '')
						if (!FileManager.default.fileExists(atPath = cacheDirPath)) {
							pluginLog(`图片缓存目录${cacheDirPath}不存在`)
							UTSiOS.try(FileManager.default.createDirectory(atPath = cacheDirPath, withIntermediateDirectories = true), "?")
							pluginLog(`创建图片缓存目录${cacheDirPath}成功`)
						} else {
							pluginLog(`图片缓存目录${cacheDirPath}已存在`)
						}
						pluginLog('iconurl:::::', icon)
						let iconURL = URL(string = icon!)
						pluginLog('iconURL', iconURL)
						let annoID = markerInfo.getString('id')
						let cacheImageURL = cacheDirectory.appendingPathComponent(icon!.powmd5)
						let cacheImagePath = cacheImageURL.absoluteString.replace('file://', '')
						let iconViewWithCallout = new UIView()
						iconViewWithCallout.isOpaque = false
						pluginLog(`扎针id${annoID},图片缓存路径:${cacheImagePath}`)
						let iconImageView = new UIImageView()
						iconImageView.backgroundColor = UIColor.clear
						iconViewWithCallout.addSubview(iconImageView)

						let setImage2AnnoView = (iconImage : UIImage, leftIconImage : UIImage | null, rightIconImage : UIImage | null) => {
							var processedImage = iconImage
							let scale = UIScreen.main.scale
							let rotate = markerInfo.getNumber('rotate')
							iconImageView.frame = CGRect(x = 0, y = 0, width = 30, height = 40)
							if (moveCalloutOnly == true) {
								iconImageView.frame = CGRect(x = CGFloat(0), y = CGFloat(0), width = CGFloat(0), height = CGFloat(0))
								iconImageView.image = nil
								iconViewWithCallout.frame = iconImageView.frame
							} else {
								if (iconWidth != null && iconHeight != null) {
									processedImage = resizeImage(processedImage, iconWidth!, iconHeight!)
									pluginLog(`扎针id${annoID}指定尺寸宽${iconWidth},高${iconHeight}`)
									// 像素转换为 points
									let iconWidthPoints = CGFloat(iconWidth!.toDouble() / scale)
									let iconHeightPoints = CGFloat(iconHeight!.toDouble() / scale)
									iconImageView.frame = CGRect(x = 0, y = 0, width = iconWidthPoints, height = iconHeightPoints)
								}
								if (rotate != null) {
									processedImage = rotateImage(processedImage, rotate!.toFloat())
									iconImageView.frame = CGRect(x = CGFloat(0), y = CGFloat(0), width = processedImage.size.width, height = processedImage.size.height)
								}
								// 处理圆角
								let iconRadius = markerInfo.getNumber('iconRadius')
								if (iconRadius != null) {
									pluginLog(`扎针id${annoID}设置圆角${iconRadius}px`)
									processedImage = roundedImage(processedImage, iconRadius!)
								}
								iconViewWithCallout.frame = iconImageView.frame
								iconImageView.image = processedImage
							}

							let iconWidth = markerInfo.getNumber('iconWidth')
							let iconHeight = markerInfo.getNumber('iconHeight')
							if (iconWidth == null) {
								iconWidth = Number(30)
							}
							if (iconHeight == null) {
								iconHeight = Number(40)
							}
							if (rotate == null && moveCalloutOnly == false) {
								let widthPoints = CGFloat(iconWidth!.toDouble() / scale)
								let heightPoints = CGFloat(iconHeight!.toDouble() / scale)
								iconImageView.frame = CGRect(x = CGFloat(0), y = CGFloat(0), width = widthPoints, height = heightPoints)
							}

							let anchor = markerInfo.getString('anchor')
							if (anchor == null) {
								anchor = 'center'
							}
							if (markerInfo['callout'] == null || moveIconOnly == true) {
								iconViewWithCallout.frame = iconImageView.frame
							} else {
								let calloutObj = markerInfo['callout'] as UTSJSONObject
								let calloutText = calloutObj.getString('content')
								if (calloutText == null) {
									calloutText = markerInfo.getString('title')
								}
								if (calloutText == null || calloutText!.length == 0) {
									pluginLog('自定义气泡缺少content字段, id:' + annoID!)
								}
								let fontSize = calloutObj.getNumber('fontSize')
								if (fontSize == null) {
									fontSize = Number(12)
								}

								// 创建水平容器，用于放置左图标、文字、右图标
								let contentView = new UIView()
								var currentX = CGFloat(0)
								let padding = calloutObj.getNumber('padding')
								if (padding == null) {
									padding = Number(5)
								}
								let paddingCGFloat = CGFloat(padding!.toFloat())
								currentX = paddingCGFloat

								var contentHeight = CGFloat(0)

								// 处理左图标（使用预加载的图片）
								let leftIcon = calloutObj.getJSON('leftIcon')
								if (leftIcon != null && leftIconImage != null) {
									let leftIconWidth = leftIcon.getNumber('width')
									let leftIconHeight = leftIcon.getNumber('height')
									if (leftIconWidth != null && leftIconHeight != null) {
										let leftIconImageView = new UIImageView()
										// 像素转 points
										let leftIconWidthPoints = CGFloat(leftIconWidth!.toDouble() / scale)
										let leftIconHeightPoints = CGFloat(leftIconHeight!.toDouble() / scale)
										leftIconImageView.frame = CGRect(x = currentX, y = paddingCGFloat, width = leftIconWidthPoints, height = leftIconHeightPoints)
										leftIconImageView.contentMode = UIView.ContentMode.scaleAspectFill
										leftIconImageView.clipsToBounds = true
										// 使用预加载的图片
										let resizedLeftIcon = resizeImage(leftIconImage!, leftIconWidth!, leftIconHeight!)
										leftIconImageView.image = resizedLeftIcon
										contentView.addSubview(leftIconImageView)
										pluginLog(`左图标已设置, frame: x=${currentX}, w=${leftIconWidthPoints}, h=${leftIconHeightPoints}`)

										currentX = currentX + leftIconWidthPoints + 5
										if (leftIconHeightPoints > contentHeight) {
											contentHeight = leftIconHeightPoints
										}
									}
								}

								// 创建文字 label
								let label = new UILabel()
								label.text = calloutText
								label.font = UIFont.systemFont(ofSize = CGFloat(fontSize!.toFloat()))
								let textColor = calloutObj.getString('textColor')
								if (textColor != null) {
									label.textColor = parseColorForOverlay(textColor!)
								}
								label.sizeToFit()
								label.frame = CGRect(x = currentX, y = paddingCGFloat, width = label.frame.size.width, height = label.frame.size.height)
								contentView.addSubview(label)
								currentX = currentX + label.frame.size.width + 5
								if (label.frame.size.height > contentHeight) {
									contentHeight = label.frame.size.height
								}

								// 处理右图标（使用预加载的图片）
								let rightIcon = calloutObj.getJSON('rightIcon')
								if (rightIcon != null && rightIconImage != null) {
									let rightIconWidth = rightIcon.getNumber('width')
									let rightIconHeight = rightIcon.getNumber('height')
									if (rightIconWidth != null && rightIconHeight != null) {
										let rightIconImageView = new UIImageView()
										// 像素转 points
										let rightIconWidthPoints = CGFloat(rightIconWidth!.toDouble() / scale)
										let rightIconHeightPoints = CGFloat(rightIconHeight!.toDouble() / scale)
										rightIconImageView.frame = CGRect(x = currentX, y = paddingCGFloat, width = rightIconWidthPoints, height = rightIconHeightPoints)
										rightIconImageView.contentMode = UIView.ContentMode.scaleAspectFill
										rightIconImageView.clipsToBounds = true
										// 使用预加载的图片
										let resizedRightIcon = resizeImage(rightIconImage!, rightIconWidth!, rightIconHeight!)
										rightIconImageView.image = resizedRightIcon
										contentView.addSubview(rightIconImageView)
										pluginLog(`右图标已设置, frame: x=${currentX}, w=${rightIconWidthPoints}, h=${rightIconHeightPoints}`)

										currentX = currentX + rightIconWidthPoints
										if (rightIconHeightPoints > contentHeight) {
											contentHeight = rightIconHeightPoints
										}
									}
								}

								// 调整所有子视图的垂直居中
								currentX = currentX + paddingCGFloat
								let totalHeight = contentHeight + paddingCGFloat * 2
								contentView.frame = CGRect(x = CGFloat(0), y = CGFloat(0), width = currentX, height = totalHeight)

								// 垂直居中所有子视图
								for subview in contentView.subviews {
									let centerY = (totalHeight - subview.frame.size.height) / 2
									subview.frame = CGRect(x = subview.frame.origin.x, y = centerY, width = subview.frame.size.width, height = subview.frame.size.height)
								}

								// 设置背景和边框
								let labelBg = UIView()
								let bgColor = calloutObj.getString('bgColor')
								if (bgColor != null) {
									labelBg.backgroundColor = parseColorForOverlay(bgColor!)
								}
								let borderRadius = calloutObj.getNumber('borderRadius')
								if (borderRadius != null) {
									labelBg.layer.cornerRadius = CGFloat(borderRadius!.toFloat())
									labelBg.layer.masksToBounds = true
								}
								let borderWidth = calloutObj.getNumber('borderWidth')
								let borderColor = calloutObj.getString('borderColor')
								if (borderWidth != null) {
									labelBg.layer.borderWidth = CGFloat(borderWidth!.toFloat())
								}
								if (borderColor != null) {
									labelBg.layer.borderColor = parseColorForOverlay(borderColor!).cgColor
								}

								labelBg.frame = contentView.frame
								labelBg.addSubview(contentView)
								iconViewWithCallout.addSubview(labelBg)

								if (moveCalloutOnly == true) {
									let iconHeightForOffset = markerInfo.getNumber('iconHeight')
									if (iconHeightForOffset == null) {
										iconHeightForOffset = Number(40)
									}
									let anchorForOffset = markerInfo.getString('anchor')
									if (anchorForOffset == null) {
										anchorForOffset = 'center'
									}
									let iconOffset = anchorForOffset == 'bottomCenter' ? CGFloat(iconHeightForOffset!.toDouble() / scale) : CGFloat(iconHeightForOffset!.toDouble() / scale / 2)
									let spacerHeight = iconOffset + 5
									iconViewWithCallout.frame = CGRect(x = CGFloat(0), y = CGFloat(0), width = labelBg.frame.size.width, height = labelBg.frame.size.height + spacerHeight)
									anchor = 'bottomCenter'
								} else {
									let imageFrameY = labelBg.frame.size.height + 5
									let imageFrameX = CGFloat(0)
									if (labelBg.frame.size.width > iconImageView.frame.size.width) {
										imageFrameX = (labelBg.frame.size.width - iconImageView.frame.size.width) / 2
									}
									iconImageView.frame = CGRect(x = imageFrameX, y = imageFrameY, width = iconImageView.frame.size.width, height = iconImageView.frame.size.height)
									iconViewWithCallout.frame = CGRect(x = CGFloat(0), y = CGFloat(0), width = max(iconImageView.frame.size.width, labelBg.frame.size.width), height = imageFrameY + iconImageView.frame.size.height)
									anchor = 'bottomCenter' // 如果存在气泡,锚点固定为底部中心
								}
							}

							annoView!.image = iconViewWithCallout.toImage()
							if (anchor == 'bottomCenter') {
								let yOffset = annoView!.image.size.height / 2 * -1
								annoView!.centerOffset = CGPoint(x = CGFloat(0), y = CGFloat(yOffset))
							} else {
								annoView!.centerOffset = CGPoint(x = CGFloat(0), y = CGFloat(0))
							}
							annoView!.transform = CGAffineTransform(rotationAngle = CGFloat(0))
						}

						// 预加载 callout 中的图标
						let preloadCalloutIcons = (mainImage: UIImage, completion: (mainImg: UIImage, leftImg: UIImage | null, rightImg: UIImage | null) => void) => {
							if (moveIconOnly == true) {
								completion(mainImage, null, null)
								return
							}
							let calloutObj = markerInfo['callout'] as UTSJSONObject | null
							if (calloutObj == null) {
								// 没有 callout，直接回调
								completion(mainImage, null, null)
								return
							}

							let leftIcon = calloutObj!.getJSON('leftIcon')
							let rightIcon = calloutObj!.getJSON('rightIcon')
							let leftIconUrl = leftIcon?.getString('url')
							let rightIconUrl = rightIcon?.getString('url')

							// 如果没有左右图标，直接回调
							if (leftIconUrl == null && rightIconUrl == null) {
								completion(mainImage, null, null)
								return
							}

							var leftIconImage: UIImage | null = null
							var rightIconImage: UIImage | null = null
							var leftLoaded = leftIconUrl == null
							var rightLoaded = rightIconUrl == null

							let checkAndComplete = () => {
								if (leftLoaded && rightLoaded) {
									runInMain(() => {
										completion(mainImage, leftIconImage, rightIconImage)
									})
								}
							}

							// 加载左图标
							if (leftIconUrl != null) {
								pluginLog(`开始预加载左图标: ${leftIconUrl}`)
								calloutIconImageFromUrl(leftIconUrl, (image) => {
									pluginLog(`左图标预加载完成: ${image != null}`)
									leftIconImage = image
									leftLoaded = true
									checkAndComplete()
								})
							}

							// 加载右图标
							if (rightIconUrl != null) {
								pluginLog(`开始预加载右图标: ${rightIconUrl}`)
								calloutIconImageFromUrl(rightIconUrl, (image) => {
									pluginLog(`右图标预加载完成: ${image != null}`)
									rightIconImage = image
									rightLoaded = true
									checkAndComplete()
								})
							}
						}

						let isLocalIconFile = icon != null && icon!.startsWith('http') == false && FileManager.default.fileExists(atPath = icon!)
						if (moveCalloutOnly == true) {
							preloadCalloutIcons(UIImage(), (mainImg, leftImg, rightImg) => {
								setImage2AnnoView(mainImg, leftImg, rightImg)
							})
						} else if (iconBase64Image != null) {
							// 预加载 callout 图标后再设置
							preloadCalloutIcons(iconBase64Image!, (mainImg, leftImg, rightImg) => {
								setImage2AnnoView(mainImg, leftImg, rightImg)
							})
						} else if (isLocalIconFile) {
							let localImage = UIImage(contentsOfFile = icon!)
							if (localImage != null) {
								preloadCalloutIcons(localImage!, (mainImg, leftImg, rightImg) => {
									setImage2AnnoView(mainImg, leftImg, rightImg)
								})
							} else {
								pluginLog(`扎针id${annoID}, 本地图片加载失败:${icon}`)
							}
						} else if (FileManager.default.fileExists(atPath = cacheImagePath)) {
							pluginLog(`扎针id${annoID},缓存图片存在`)
							let cachedImage = UIImage(contentsOfFile = cacheImagePath)
							if (cachedImage != nil) {
								pluginLog(`扎针id${annoID},缓存图片加载成功`)
								// 预加载 callout 图标后再设置
								preloadCalloutIcons(cachedImage!, (mainImg, leftImg, rightImg) => {
									setImage2AnnoView(mainImg, leftImg, rightImg)
								})
							} else {
								pluginLog(`扎针id${annoID}, 缓存图片存在，但是转成UIImage失败`);
							}
						} else {
							pluginLog(`扎针id${annoID}, 缓存图片不存在`)
							let task = URLSession.shared.dataTask(with = iconURL!, completionHandler = (data, response, error) => {
								if (error != nil) {
									pluginLog(`扎针id${annoID}, 网络加载图片失败`)
									return
								}
								if (data != nil) {
									runInMain(() => {
										let image = UIImage(data = data!)
										if (image != nil) {
											pluginLog(`扎针id${annoID}, 网络加载图片成功`)
											let imageData = image!.pngData()
											if (imageData != nil) {
												let imageDataSure = imageData as Data
												UTSiOS.try(imageDataSure.write(to = cacheImageURL), "?")
												pluginLog(`扎针id${annoID}, 图片缓存成功`)
												// 预加载 callout 图标后再设置
												preloadCalloutIcons(image!, (mainImg, leftImg, rightImg) => {
													setImage2AnnoView(mainImg, leftImg, rightImg)
												})
											} else {
												pluginLog(`扎针id${annoID}, 图片缓存UIImagePNGRepresentation失败`)
											}
										} else {
											pluginLog(`扎针id${annoID}, 网络加载图片返回data，但是生成UIImage失败`)
										}
									})
								} else {
									pluginLog(`扎针id${annoID}, 网络加载图片返回data为空`)
								}
							})
							task.resume()
						}
						return annoView
					}
				}

			} else {
				pluginLog(`annotation type:${typeof annotation}`);
			}

			return null
		}
		private regionChangeDetail(mapView : MAMapView) : UTSJSONObject {
			let bounds = mapView.bounds
			let leftTopPoint = CGPoint(x = CGFloat(0), y = CGFloat(0))
			let rightBottomPoint = CGPoint(x = bounds.size.width, y = bounds.size.height)
			let leftTop = mapView.convert(leftTopPoint, toCoordinateFrom = mapView)
			let rightBottom = mapView.convert(rightBottomPoint, toCoordinateFrom = mapView)
			let detail = new UTSJSONObject()
			detail.set('centerLat', mapView.centerCoordinate.latitude)
			detail.set('centerLon', mapView.centerCoordinate.longitude)
			detail.set('zoom', mapView.zoomLevel)
			detail.set('rotation', mapView.rotationDegree)
			detail.set('leftTopLat', leftTop.latitude)
			detail.set('leftTopLng', leftTop.longitude)
			detail.set('rightBottomLat', rightBottom.latitude)
			detail.set('rightBottomLng', rightBottom.longitude)
			return detail
		}
		mapViewDidFinishLoadingMap(@argumentLabel("_") mapView : MAMapView) {
			let detail = new UTSJSONObject()
			detail.set('loaded', true)
			let args = new Map<string, any>()
			args['detail'] = JSON.stringify(detail)
			this.component.$emit('mapLoaded', args)
		}
		mapView(@argumentLabel("_") mapView : MAMapView, @argumentLabel("regionWillChangeAnimated") animated : Boolean, @argumentLabel("") wasUserAction : Boolean) {
			let detail = this.regionChangeDetail(mapView)
			let args = new Map<string, any>()
			args['detail'] = JSON.stringify(detail)
			this.component.$emit('regionWillChange', args)
		}
		mapView(@argumentLabel("_") mapView : MAMapView, @argumentLabel("regionDidChangeAnimated") animated : Boolean, @argumentLabel("") wasUserAction : Boolean) {
			let detail = this.regionChangeDetail(mapView)
			let args = new Map<string, any>()
			args['detail'] = JSON.stringify(detail)
			this.component.$emit('regionDidChange', args)
		}
		mapView(@argumentLabel("_") mapView : MAMapView, @argumentLabel("didSingleTappedAt") coordinate : CLLocationCoordinate2D) {
			let tapLat = parseFloat(`${coordinate.latitude}`)
			let tapLng = parseFloat(`${coordinate.longitude}`)
			for (let index = this.circlesCache.length - 1; index >= 0; index--) {
				let circleInCache = this.circlesCache[index]
				let circle = circleInCache.get('circle') as MACircle
				let circleLat = parseFloat(`${circle.coordinate.latitude}`)
				let circleLng = parseFloat(`${circle.coordinate.longitude}`)
				let distance = this.distanceMeters(tapLat, tapLng, circleLat, circleLng)
				if (distance <= circle.radius) {
					this.emitOverlayClick('circle', circleInCache, coordinate)
					return
				}
			}
			for (let index = this.polygonsCache.length - 1; index >= 0; index--) {
				let polygonInCache = this.polygonsCache[index]
				let polygonInfo = polygonInCache.get('info') as UTSJSONObject
				let points = polygonInfo.getArray('points') as Array<string>
				if (points != null && this.pointInPolygon(tapLat, tapLng, points)) {
					this.emitOverlayClick('polygon', polygonInCache, coordinate)
					return
				}
			}
			let detail = {
				'lat': coordinate.latitude,
				'lng': coordinate.longitude,
			}
			let args = new Map<string, any>()
			args['detail'] = JSON.stringify(detail)
			this.component.$emit('mapClick', args)
		}

	}


	/**
	 * 定义回调类或者代理类的实例
	 * [可选实现]
	 */
</script>

<style>

</style>
