<template>
    <view>
    </view>
</template>

<script lang="uts">
    import TextUtils from 'android.text.TextUtils';
    import Button from 'android.widget.Button';
    import View from 'android.view.View';
    import { LinearLayout, TextView } from 'android.widget'
    import { File, FileOutputStream } from 'java.io'
    import { URL } from 'java.net'
    import { Context } from 'android.content'
    import { BitmapFactory, Bitmap, Color, Paint, Typeface, Point, Canvas } from 'android.graphics'
    import { GradientDrawable } from 'android.graphics.drawable'
    import { MapView, AMap, CameraUpdateFactory } from 'com.amap.api.maps';
    import { MyLocationStyle, LatLng, MarkerOptions, BitmapDescriptorFactory, BitmapDescriptor, PolylineOptions, Polyline, Marker, CircleOptions, Circle, Polygon, PolygonOptions, LatLngBounds, CameraPosition, VisibleRegion, HeatMapLayerOptions, HeatMapLayer, WeightedLatLng, Gradient, HeatmapTileProvider, TileOverlayOptions, TileOverlay, CustomMapStyleOptions, MultiPointOverlayOptions, MultiPointOverlay, MultiPointItem } from 'com.amap.api.maps.model'
    import Marker from 'com.amap.api.maps.model.Marker';
    import { MovingPointOverlay } from 'com.amap.api.maps.utils.overlay'
    import { ViewCompat } from "androidx.core.view";
    import ImageView from 'android.widget.ImageView';
    import Space from 'android.widget.Space';
    import Camera from 'android.graphics.Camera';
    import { PowCallback } from "../interface"
    import { pluginLog } from '../interface'
    import { SimpleDateFormat } from 'java.text'
    import nu from 'com.amap.api.col.3nsl.nu';
    import Gravity from "android.view.Gravity";
    import CircleLayout from 'io.dcloud.feature.weex.adapter.widget.refresh.CircleLayout';


    function runInMain(codes : () => void) {
        UTSAndroid.getDispatcher("main").async(function (_) {
            codes()
        }, null)
    }

	function parsePolylineLineCapType(lineCapType : string | null) : PolylineOptions.LineCapType | null {
		if (lineCapType == null) {
			return null
		}
		switch (lineCapType) {
			case 'LineCapButt':
				return PolylineOptions.LineCapType.LineCapButt
			case 'LineCapRound':
				return PolylineOptions.LineCapType.LineCapRound
			case 'LineCapSquare':
				return PolylineOptions.LineCapType.LineCapSquare
			case 'LineCapArrow':
				return PolylineOptions.LineCapType.LineCapArrow
			default:
				pluginLog(`不支持的lineCapType:${lineCapType}`)
				return null
		}
	}

	function parsePolylineLineJoinType(lineJoinType : string | null) : PolylineOptions.LineJoinType | null {
		if (lineJoinType == null) {
			return null
		}
		switch (lineJoinType) {
			case 'LineJoinBevel':
				return PolylineOptions.LineJoinType.LineJoinBevel
			case 'LineJoinMiter':
				return PolylineOptions.LineJoinType.LineJoinMiter
			case 'LineJoinRound':
				return PolylineOptions.LineJoinType.LineJoinRound
			default:
				pluginLog(`不支持的lineJoinType:${lineJoinType}`)
				return null
		}
	}

	function normalizePolylineColorList(colorList : Array<string> | null, pointCount : number) : Array<string> | null {
		if (colorList == null || colorList.length == 0 || pointCount < 2) {
			return null
		}
		let segmentCount = pointCount - 1
		let normalizedColorList = [] as Array<string>
		for (let i = 0; i < segmentCount; i++) {
			let colorIndex = i
			if (colorIndex >= colorList.length) {
				colorIndex = colorList.length - 1
			}
			normalizedColorList.push(colorList[colorIndex])
		}
		return normalizedColorList
	}

	const IMAGE_IO_MAX_CONCURRENT = 3
		let _imageIoRunningCount = 0
		let _imageIoQueue = [] as Array<() => void>

		function runImageIo(task : () => void) {
			runInMain(() => {
				_imageIoQueue.push(task)
				drainImageIoQueue()
			})
		}

		function drainImageIoQueue() {
			while (_imageIoRunningCount < IMAGE_IO_MAX_CONCURRENT) {
				if (_imageIoQueue.length == 0) {
					return
				}
				let nextTask = _imageIoQueue.shift()
				if (nextTask == null) {
					return
				}
				_imageIoRunningCount++
				UTSAndroid.getDispatcher("io").async(function (_) {
					try {
						nextTask()
					} catch (e) {
						pluginLog(`图片任务执行异常:${e}`)
					} finally {
						runInMain(() => {
							if (_imageIoRunningCount > 0) {
								_imageIoRunningCount--
							}
							drainImageIoQueue()
						})
					}
				}, null)
			}
		}

	let _httpBitmapInflightCallbacks = new Map<string, Array<(bitmap : Bitmap | null) => void>>()

	function notifyHttpBitmapCallbacks(url : string, bitmap : Bitmap | null) {
		let callbacks = _httpBitmapInflightCallbacks.get(url)
		if (callbacks == null) {
			return
		}
		_httpBitmapInflightCallbacks.delete(url)
		for (let i = 0; i < callbacks.length; i++) {
			let cb = callbacks[i]
			cb(bitmap)
		}
	}

	function loadHttpBitmapWithCache(url : string, cb : (bitmap : Bitmap | null) => void) {
		if (url.length == 0) {
			runInMain(() => {
				cb(null)
			})
			return
		}
		let callbacks = _httpBitmapInflightCallbacks.get(url)
		if (callbacks != null) {
			callbacks.push(cb)
			return
		}
		_httpBitmapInflightCallbacks.set(url, [cb])

		runImageIo(() => {
			let bitmap : Bitmap | null = null
			try {
				let file = new File(UTSAndroid.getUniActivity()!.getCacheDir(), url.hashCode().toString())
				if (file.exists()) {
					bitmap = BitmapFactory.decodeFile(file.getAbsolutePath())
				} else {
					let stream = new URL(url).openStream()
					try {
						bitmap = BitmapFactory.decodeStream(stream)
					} finally {
						stream.close()
					}
					if (bitmap != null) {
						let fos = new FileOutputStream(file)
						try {
							bitmap.compress(Bitmap.CompressFormat.PNG, 100, fos)
						} finally {
							fos.close()
						}
					}
				}
			} catch (e) {
				pluginLog(`下载或解码图片失败 url=${url}, err=${e}`)
			}
			runInMain(() => {
				notifyHttpBitmapCallbacks(url, bitmap)
			})
		})
	}

    function bitmapDescriptorFromUrlOrBase64(icon : string | null, iconBase64 : string | null, cb : (bitmapDescriptor : BitmapDescriptor) => void) {
        let iconBase64Bitmap : Bitmap | null = null
        if (iconBase64 != null) {
            try {
                iconBase64Bitmap = powuts.base64ToBitmap(iconBase64!)
            } catch (e) {
                pluginLog(`base64转bitmap失败:${e}`)
            }
        }
        if (iconBase64Bitmap != null) {
            let bitmapDescriptor = BitmapDescriptorFactory.fromBitmap(iconBase64Bitmap);
            runInMain(() => {
                cb(bitmapDescriptor!)
            })
        } else if (icon != null) {
            if (icon!.startsWith('http')) {
                loadHttpBitmapWithCache(icon!, (bitmap) => {
                    let bitmapDescriptor = bitmap != null
                        ? BitmapDescriptorFactory.fromBitmap(bitmap)
                        : BitmapDescriptorFactory.defaultMarker()
                    runInMain(() => {
                        cb(bitmapDescriptor!)
                    })
                })
            } else {
                runInMain(() => {
                    cb(BitmapDescriptorFactory.defaultMarker())
                })
            }
		} else {
			runInMain(() => {
				cb(BitmapDescriptorFactory.defaultMarker())
			})
        }
    }

	function bitmapFromUrlOrBase64(icon : string | null, iconBase64 : string | null, width : number | null, height : number | null, cb : (bitmap : Bitmap | null) => void) {
	    let iconBase64Bitmap : Bitmap | null = null
	    if (iconBase64 != null) {
            try {
	            iconBase64Bitmap = powuts.base64ToBitmap(iconBase64!)
            } catch (e) {
                pluginLog(`base64转bitmap失败:${e}`)
            }
	    }
	    if (iconBase64Bitmap != null) {
	        if (width != null && height != null) {
                try {
	                iconBase64Bitmap = Bitmap.createScaledBitmap(iconBase64Bitmap, width.toInt(), height.toInt(), true)
                } catch (e) {
                    pluginLog(`bitmap缩放失败:${e}`)
                }
	        }
	        runInMain(() => {
	            cb(iconBase64Bitmap!)
	        })
	    } else if (icon != null) {
	        if (icon!.startsWith('http')) {
                loadHttpBitmapWithCache(icon!, (bitmap) => {
	                if (bitmap != null && width != null && height != null) {
                        try {
	                        bitmap = Bitmap.createScaledBitmap(bitmap, width.toInt(), height.toInt(), true)
                        } catch (e) {
                            pluginLog(`bitmap缩放失败:${e}`)
                        }
	                }
	                runInMain(() => {
	                    cb(bitmap)
	                })
                })
	        } else if (new File(icon!.replace('file://', '')).exists()) {
                UTSAndroid.getDispatcher("io").async(function (_) {
                    let bitmap : Bitmap | null = null
                    try {
                        bitmap = BitmapFactory.decodeFile(icon!.replace('file://', ''))
                        if (bitmap != null && width != null && height != null) {
                            bitmap = Bitmap.createScaledBitmap(bitmap, width.toInt(), height.toInt(), true)
                        }
                    } catch (e) {
                        pluginLog(`本地图片读取失败:${e}`)
                    }
                    runInMain(() => {
                        cb(bitmap)
                    })
                }, null)
	        } else {
	            runInMain(() => {
	                cb(null)
	            })
	        }
	    } else {
	        runInMain(() => {
	            cb(null)
	        })
	    }
	}

	function rotateBitmap(source : Bitmap, angle : Float) : Bitmap {
	    let width = source.getWidth()
	    let height = source.getHeight()
	    let output = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
	    let canvas = new android.graphics.Canvas(output)
	    let matrix = new android.graphics.Matrix()
	    matrix.postTranslate((-width / 2).toFloat(), (-height / 2).toFloat())
	    matrix.postRotate(angle)
	    matrix.postTranslate((width / 2).toFloat(), (height / 2).toFloat())
	    let paint = new android.graphics.Paint()
	    paint.setAntiAlias(true)
	    paint.setFilterBitmap(true)
	    canvas.drawBitmap(source, matrix, paint)
	    return output
	}

	function checkAndRequestStoragePermissionInside(callback : (res : UTSJSONObject) => void) {
		pluginLog('检查存储权限');
		const permissionLocation = ["android.permission.READ_EXTERNAL_STORAGE"]
		if (callback != null) {
			let errInfo = {
				'errCode': 0,
				'msg': '用户同意授权'
			}
			if (UTSAndroid.checkSystemPermissionGranted(UTSAndroid.getUniActivity()!, permissionLocation)) {
				pluginLog('用户同意授权');
				callback(errInfo)
				return
			}
			UTSAndroid.requestSystemPermission(UTSAndroid.getUniActivity()!, permissionLocation, function (allRight : boolean, _ : string[]) {
				if (allRight) {
					pluginLog('用户同意授权');
					callback(errInfo)
				} else {
					// 用户仅同意了 grantedList中的权限
					pluginLog('用户拒绝授权');
					errInfo['errCode'] = -1
					errInfo['msg'] = '用户拒绝授权'
				}
				callback(errInfo)
			}, function (doNotAskAgain : boolean, grantedList : string[]) {
				// 用户拒绝了部分权限，仅允许了grantedList中的权限
				pluginLog('用户拒绝授权');
				errInfo['errCode'] = -1
				errInfo['msg'] = '用户拒绝授权'
				callback(errInfo)
			})
		}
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
        emits: ['markerClick', 'markerDrag', 'massPointClick', 'overlayClick', 'regionWillChange', 'regionDidChange', 'mapLoaded', 'mapClick', 'mapScreenshotRes', 'screenPointByLngLatRes', 'latLngByscreenPointRes'],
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
                markersCache: [] as Array<Map<string, any>>,
                massPointsCache: [] as Array<Map<string, any>>,
                polylinesCache: [] as Array<Map<string, any>>,
                circlesCache: [] as Array<Map<string, any>>,
                polygonsCache: [] as Array<Map<string, any>>,
                didResumeMapView: false,
                didShowMapView: true,
                markerClickListener: null as PowMarkerClickListener | null,
                markerDragListener: null as PowMarkerDragListener | null,
                massPointClickListener: null as PowMassPointClickListener | null,
                tileOverlayCache:new Map<string, TileOverlay>(),
                heatMapLayers:new Map<string, TileOverlay>(),
                moveAnimationController: null as PowAmapAllMoveAnimationController | null,
                amapClickListener: null as PowAmapClickListener | null,
                cameraListener: null as PowCameraChangeListener | null,
                mapLoadedListener: null as PowMapLoadedListener | null,
                tiandituController: null as PowTiandituController | null,
                massPointsRevision: 0,
            }
        },
        /**
         * 属性变化监听器实现
         */
        watch: {
			"initlocation": {
				/**
				 * 这里监听属性变化，并进行组件内部更新
				 */
				handler(newValue : string, oldValue : string) {
					this.applyInitLocation(newValue)
				},
				immediate: true // 创建时是否通过此方法更新属性，默认值为false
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
			},
        },
        /**
         * 规则：如果没有配置expose，则methods中的方法均对外暴露，如果配置了expose，则以expose的配置为准向外暴露
         * ['publicMethod'] 含义为：只有 `publicMethod` 在实例上可用
         */
	        expose: ['notifyHostPageShow', 'notifyHostPageHide', 'addTileOverlay', 'removeTileOverlay', 'addUrlTileOverlay', 'removeUrlTileOverlay','changeCameraDegree','hideLogo', 'showHeatMap', 'removeHeatMap', 'showMyLocation', 'showTraffic', 'showMapPoi', 'showMyLocationBtn', 'showCompassBtn', 'showZoomBtn', 'enableZoomGesture', 'enableScrollGesture', 'enableTiltGesture', 'enableRotateGesture', 'getCameraInfo', 'moveTo', 'zoomTo', 'addMarkers', 'removeSomeMarkers', 'removeAllMarkers', 'moveMarkerPosition', 'changeMarker', 'changeMarkerRotate', 'updateMarkerCalloutContent', 'setMinAndZoomLevel', 'drawPolyline', 'updatePolylinePoints', 'removePolyline', 'removeAllPolylines', 'drawCircle', 'removeCircle', 'removeAllCircles', 'drawPolygon', 'updatePolygonPoints', 'removePolygon', 'removeAllPolygons', 'setVisibleIncludeMarkers', 'showScaleSize', 'setMapType', 'setCustomMapStyle', 'addMoveAnimation', 'changeLanguage', 'mapScreenshot', 'setMyLocationIcon', 'addMarkersWithHorizontalCallout', 'getScreenPointByLngLat', 'getLngLatByScreenPoint', 'addMassPoints', 'updateMassPoints', 'removeSomeMassPoints', 'removeAllMassPoints'],
	        methods: {
				applyInitLocation(location : string) {
					if (location == null || location.length == 0 || this.$el == null) {
						return
					}
					let parts = location.split(',')
					if (parts.length < 2) {
						pluginLog(`初始化位置格式错误:${location}`)
						return
					}
					let lngRaw = parseFloat(parts[0])
					let latRaw = parseFloat(parts[1])
					if (isNaN(lngRaw) || isNaN(latRaw)) {
						pluginLog(`初始化位置包含非法经纬度:${location}`)
						return
					}
					let lng = lngRaw.toDouble()
					let lat = latRaw.toDouble()
					let latlng = new LatLng(lat, lng)
					let aMap = this.$el!.getMap()
					if (parts.length > 2) {
						let zoom = parseFloat(parts[2])
						if (!isNaN(zoom)) {
							pluginLog(`初始化位置:${lng} , ${lat},  缩放:${zoom}`)
							let update = CameraUpdateFactory.newLatLngZoom(latlng, zoom.toFloat())
							aMap.moveCamera(update)
							return
						}
					}
					pluginLog(`初始化位置:${lng} , ${lat}`)
					let update = CameraUpdateFactory.newLatLng(latlng)
					aMap.moveCamera(update)
				},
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
            setHostPageVisible(visible : boolean) {
                if (this.$el == null || this.didShowMapView == visible) {
                    return
                }
                runInMain(() => {
                    if (this.$el == null) {
                        return
                    }
                    pluginLog(`setHostPageVisible visible=${visible}`)
                    this.$el!.setVisibility(visible ? View.VISIBLE : View.GONE)
                    if (visible) {
                        this.$el!.requestLayout()
                        this.$el!.invalidate()
                    }
                    this.didShowMapView = visible
                })
            },
            notifyHostPageShow() {
                this.setHostPageVisible(true)
                if (this.$el == null || this.didResumeMapView) {
                    return
                }
                runInMain(() => {
                    if (this.$el == null) {
                        return
                    }
                    this.$el!.onResume()
                    this.didResumeMapView = true
                })
            },
            notifyHostPageHide() {
                if (this.$el != null && this.didResumeMapView) {
                    runInMain(() => {
                        if (this.$el == null) {
                            return
                        }
                        this.$el!.onPause()
                        this.didResumeMapView = false
                    })
                }
                this.setHostPageVisible(false)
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
                this.tiandituController!.update(useTiandituYingxiang, useTiandituZhuji, keyTianditu)
            },
            updateSimpleMarkerIconInPlace(markerInCache : Map<string, any>, markerInfo : UTSJSONObject) {
                let marker = markerInCache.get('marker') as Marker
                let icon = markerInfo.getString('icon')
                let iconBase64 = markerInfo.getString('iconBase64')
                if (icon != null && icon.startsWith('http') == false) {
                    icon = null
                }
                if (icon == null && iconBase64 == null) {
                    runInMain(() => {
                        marker.setIcon(BitmapDescriptorFactory.defaultMarker())
                    })
                    return
                }
                let iconWidth = markerInfo.getNumber('iconWidth')
                let iconHeight = markerInfo.getNumber('iconHeight')
                bitmapFromUrlOrBase64(icon, iconBase64, iconWidth, iconHeight, (bitmap) => {
                    if (bitmap == null) {
                        runInMain(() => {
                            marker.setIcon(BitmapDescriptorFactory.defaultMarker())
                        })
                        return
                    }
                    let outputBitmap = bitmap!
                    let iconRadius = markerInfo.getNumber('iconRadius')
                    if (iconRadius != null) {
                        try {
                            outputBitmap = powuts.getRoundedCornerBitmap(outputBitmap, iconRadius.toInt())
                        } catch (e) {
                            pluginLog(`updateSimpleMarkerIconInPlace 圆角处理失败:${e}`)
                        }
                    }
                    let rotate = markerInfo.getNumber('rotate')
                    if (rotate != null) {
                        outputBitmap = rotateBitmap(outputBitmap, rotate.toFloat())
                    }
                    runInMain(() => {
                        marker.setIcon(BitmapDescriptorFactory.fromBitmap(outputBitmap))
                    })
                })
            },
            createMarkerCacheEntry(id : string, marker : Marker, markerInfo : UTSJSONObject, calloutRootView : View | null = null, calloutTextView : TextView | null = null) : Map<string, any> {
                let markerInCache = new Map<string, any>()
                markerInCache.set('id', id)
                markerInCache.set('marker', marker)
                markerInCache.set('info', markerInfo)
                if (calloutRootView != null) {
                    markerInCache.set('calloutRootView', calloutRootView)
                }
                if (calloutTextView != null) {
                    markerInCache.set('calloutTextView', calloutTextView)
                }
                return markerInCache
            },
            createMassPointCacheEntry(id : string, overlay : MultiPointOverlay, overlayInfo : UTSJSONObject) : Map<string, any> {
                let overlayInCache = new Map<string, any>()
                overlayInCache.set('id', id)
                overlayInCache.set('overlay', overlay)
                overlayInCache.set('info', overlayInfo)
                return overlayInCache
            },
            getMassPointAnchorU(anchor : string | null) : Float {
                if (anchor == 'bottomCenter') {
                    return 0.5.toFloat()
                }
                return 0.5.toFloat()
            },
            getMassPointAnchorV(anchor : string | null) : Float {
                if (anchor == 'bottomCenter') {
                    return 1.0.toFloat()
                }
                return 0.5.toFloat()
            },
            createMassPointItems(itemsArray : Array<UTSJSONObject> | null) : Array<MultiPointItem> {
                let massPointItems = [] as Array<MultiPointItem>
                if (itemsArray == null) {
                    return massPointItems
                }
                for (let i = 0; i < itemsArray.length; i++) {
                    let itemObj = itemsArray[i] as UTSJSONObject
                    let lat = itemObj.getNumber('lat')
                    let lng = itemObj.getNumber('lng')
                    if (lat == null || lng == null) {
                        continue
                    }
                    let item = new MultiPointItem(new LatLng(lat.toDouble(), lng.toDouble()))
                    let id = itemObj.getString('id')
                    if (id != null) {
                        item.setCustomerId(id)
                    }
                    let title = itemObj.getString('title')
                    if (title != null) {
                        item.setTitle(title)
                    }
                    let subtitle = itemObj.getString('subtitle')
                    if (subtitle != null) {
                        item.setSnippet(subtitle)
                    }
                    item.setObject(itemObj)
                    massPointItems.push(item)
                }
                return massPointItems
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
                let normalized = rotate.toDouble() % 360
                if (normalized < 0) {
                    normalized = normalized + 360
                }
                return normalized
            },
            approximateMassPointRotate(rotate : Number | null) : number {
                let bucketSize = 360 / 12
                let normalized = this.normalizeMassPointRotate(rotate)
                let bucketIndex = Math.floor((normalized + bucketSize / 2) / bucketSize) % 12
                return bucketIndex * bucketSize
            },
            createMassPointOverlayInfo(itemObj : UTSJSONObject, overlayId : string, bucketRotate : number) : UTSJSONObject {
                let overlayInfo = {
                    id: overlayId,
                    rotate: bucketRotate,
                    anchor: itemObj.getString('anchor') == null ? 'center' : itemObj.getString('anchor')
                }
                let icon = itemObj.getString('icon')
                if (icon != null) {
                    overlayInfo['icon'] = icon
                }
                let iconBase64 = itemObj.getString('iconBase64')
                if (iconBase64 != null) {
                    overlayInfo['iconBase64'] = iconBase64
                }
                let iconWidth = itemObj.getNumber('iconWidth')
                if (iconWidth != null) {
                    overlayInfo['iconWidth'] = iconWidth
                }
                let iconHeight = itemObj.getNumber('iconHeight')
                if (iconHeight != null) {
                    overlayInfo['iconHeight'] = iconHeight
                }
                return JSON.parseObject(JSON.stringify(overlayInfo))!
            },
            isSameMassPointOverlayGroup(groupInfo : UTSJSONObject, itemObj : UTSJSONObject, bucketRotate : number) : boolean {
                let itemAnchor = itemObj.getString('anchor') == null ? 'center' : itemObj.getString('anchor')
                let groupRotate = groupInfo.getNumber('rotate')
                return groupRotate != null && groupRotate.toDouble() == bucketRotate &&
                    this.sameMassPointStyleValue(groupInfo.getString('icon'), itemObj.getString('icon')) &&
                    this.sameMassPointStyleValue(groupInfo.getString('iconBase64'), itemObj.getString('iconBase64')) &&
                    this.sameMassPointStyleNumber(groupInfo.getNumber('iconWidth'), itemObj.getNumber('iconWidth')) &&
                    this.sameMassPointStyleNumber(groupInfo.getNumber('iconHeight'), itemObj.getNumber('iconHeight')) &&
                    this.sameMassPointStyleValue(groupInfo.getString('anchor'), itemAnchor)
            },
            copyMassPointStyleValue(targetObj : UTSJSONObject, sourceObj : UTSJSONObject, key : string) {
                if (targetObj[key] != null || sourceObj[key] == null) {
                    return
                }
                targetObj[key] = sourceObj[key]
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
                        let normalizedItem = JSON.parseObject(JSON.stringify(groupedItems[itemIndex]))!
                        this.copyMassPointStyleValue(normalizedItem, paramsObj, 'icon')
                        this.copyMassPointStyleValue(normalizedItem, paramsObj, 'iconBase64')
                        this.copyMassPointStyleValue(normalizedItem, paramsObj, 'iconWidth')
                        this.copyMassPointStyleValue(normalizedItem, paramsObj, 'iconHeight')
                        this.copyMassPointStyleValue(normalizedItem, paramsObj, 'anchor')
                        this.copyMassPointStyleValue(normalizedItem, paramsObj, 'rotate')
                        normalizedItems.push(normalizedItem)
                    }
                }
                return normalizedItems
            },
            buildMassPointOverlayGroups(paramsObjArray : Array<UTSJSONObject>) : Array<Map<string, any>> {
                let overlayGroups = [] as Array<Map<string, any>>
                for (let i = 0; i < paramsObjArray.length; i++) {
                    let itemObj = paramsObjArray[i] as UTSJSONObject
                    let lat = itemObj.getNumber('lat')
                    let lng = itemObj.getNumber('lng')
                    if (lat == null || lng == null) {
                        continue
                    }
                    let bucketRotate = this.approximateMassPointRotate(itemObj.getNumber('rotate'))
                    let matchedGroup : Map<string, any> | null = null
                    for (let groupIndex = 0; groupIndex < overlayGroups.length; groupIndex++) {
                        let overlayGroup = overlayGroups[groupIndex]
                        let groupInfo = overlayGroup.get('info') as UTSJSONObject
                        if (this.isSameMassPointOverlayGroup(groupInfo, itemObj, bucketRotate)) {
                            matchedGroup = overlayGroup
                            break
                        }
                    }
                    if (matchedGroup == null) {
                        let overlayId = `__pow_mass_group_${overlayGroups.length}_${bucketRotate}`
                        matchedGroup = new Map<string, any>()
                        matchedGroup.set('id', overlayId)
                        matchedGroup.set('info', this.createMassPointOverlayInfo(itemObj, overlayId, bucketRotate))
                        matchedGroup.set('items', [] as Array<UTSJSONObject>)
                        overlayGroups.push(matchedGroup)
                    }
                    let groupItems = matchedGroup.get('items') as Array<UTSJSONObject>
                    groupItems.push(itemObj)
                }
                return overlayGroups
            },
            clearMassPointOverlaysInPlace() {
                runInMain(() => {
                    for (let index = 0; index < this.massPointsCache.length; index++) {
                        let massPointInCache = this.massPointsCache[index]
                        let overlay = massPointInCache.get('overlay') as MultiPointOverlay
                        overlay.remove()
                    }
                    this.massPointsCache.clear()
                })
            },
            replaceMassPoints(paramsObjArray : Array<UTSJSONObject>) {
                let overlayGroups = this.buildMassPointOverlayGroups(this.normalizeMassPointItems(paramsObjArray))
                let revision = this.massPointsRevision + 1
                this.massPointsRevision = revision
                this.clearMassPointOverlaysInPlace()
                for (let i = 0; i < overlayGroups.length; i++) {
                    let overlayGroup = overlayGroups[i]
                    let overlayId = overlayGroup.get('id') as string
                    let overlayInfo = overlayGroup.get('info') as UTSJSONObject
                    let groupItems = overlayGroup.get('items') as Array<UTSJSONObject>
                    let overlayItems = this.createMassPointItems(groupItems)
                    let icon = overlayInfo.getString('icon')
                    let iconBase64 = overlayInfo.getString('iconBase64')
                    let iconWidth = overlayInfo.getNumber('iconWidth')
                    let iconHeight = overlayInfo.getNumber('iconHeight')
                    let rotate = overlayInfo.getNumber('rotate')
                    let anchor = overlayInfo.getString('anchor')
                    bitmapFromUrlOrBase64(icon, iconBase64, iconWidth, iconHeight, (bitmap) => {
                        let bitmapDescriptor : BitmapDescriptor = BitmapDescriptorFactory.defaultMarker()
                        if (bitmap != null) {
                            let outputBitmap = bitmap
                            if (rotate != null) {
                                outputBitmap = rotateBitmap(outputBitmap!, rotate.toFloat())
                            }
                            bitmapDescriptor = BitmapDescriptorFactory.fromBitmap(outputBitmap!)
                        }
                        runInMain(() => {
                            if (this.massPointsRevision != revision) {
                                return
                            }
                            let overlayOptions = new MultiPointOverlayOptions()
                            overlayOptions.icon(bitmapDescriptor)
                            overlayOptions.anchor(this.getMassPointAnchorU(anchor), this.getMassPointAnchorV(anchor))
                            overlayOptions.setMultiPointItems(overlayItems)
                            let overlay = this.$el!.getMap().addMultiPointOverlay(overlayOptions)
                            let overlayCache = this.createMassPointCacheEntry(overlayId, overlay, overlayInfo)
                            overlayCache.set('items', groupItems)
                            this.massPointsCache.push(overlayCache)
                        })
                    })
                }
            },
            removeMassPointOverlayById(id : string) {
                let overlayIndexToRemove = -1
                this.massPointsCache.some((overlayObj : Map<string, any>, index : number) : boolean => {
                    if (overlayObj.get('id') as string == id) {
                        overlayIndexToRemove = index
                        let overlay = overlayObj.get('overlay') as MultiPointOverlay
                        overlay.remove()
                        return true
                    }
                    return false
                })
                if (overlayIndexToRemove != -1) {
                    this.massPointsCache.splice(overlayIndexToRemove, 1)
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
                for (let index = 0; index < this.massPointsCache.length; index++) {
                    let massPointInCache = this.massPointsCache[index]
                    let cachedItems = massPointInCache.get('items') as Array<UTSJSONObject> | null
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
                this.massPointsRevision = this.massPointsRevision + 1
                this.clearMassPointOverlaysInPlace()
            },
            bitmapDescriptorFromViewSnapshot(view : View) : BitmapDescriptor | null {
                view.requestLayout()
                view.measure(0, 0)
                let measuredWidth = view.getMeasuredWidth()
                let measuredHeight = view.getMeasuredHeight()
                if (measuredWidth <= 0 || measuredHeight <= 0) {
                    return null
                }
                view.layout(0, 0, measuredWidth, measuredHeight)
                let bitmap = Bitmap.createBitmap(measuredWidth, measuredHeight, Bitmap.Config.ARGB_8888)
                let canvas = new Canvas(bitmap)
                view.draw(canvas)
                return BitmapDescriptorFactory.fromBitmap(bitmap)
            },
            updateCalloutMarkerIconInPlace(markerInCache : Map<string, any>, markerInfo : UTSJSONObject) : boolean {
                let marker = markerInCache.get('marker') as Marker | null
                let calloutRootView = markerInCache.get('calloutRootView') as View | null
                let calloutTextView = markerInCache.get('calloutTextView') as TextView | null
                if (marker == null || calloutRootView == null || calloutTextView == null) {
                    return false
                }
                let calloutObj = markerInfo.getJSON('callout')
                if (calloutObj == null) {
                    return false
                }
                let calloutText = calloutObj.getString('content')
                if (calloutText == null) {
                    calloutText = markerInfo.getString('title')
                }
                if (calloutText == null) {
                    calloutText = ''
                }
                runInMain(() => {
                    calloutTextView!.setText(calloutText)
                    calloutTextView!.requestLayout()
                    calloutTextView!.invalidate()
                    calloutRootView!.requestLayout()
                    calloutRootView!.invalidate()
                    let bitmapDescriptor = this.bitmapDescriptorFromViewSnapshot(calloutRootView!)
                    if (bitmapDescriptor != null) {
                        marker!.setIcon(bitmapDescriptor)
                    }
                })
                return true
            },
            refreshMarkerWithLatestInfo(markerIndex : number, markerInfo : UTSJSONObject) {
                let markerInCache = this.markersCache[markerIndex]
                if (markerInCache == null) {
                    return
                }
                let marker = markerInCache.get('marker') as Marker
                marker.remove()
                this.markersCache.splice(markerIndex, 1)
                this.addMarkers(JSON.stringify([markerInfo]))
            },
            buildMarkerBitmapDescriptor(markerInfo : UTSJSONObject, cb : (bitmapDescriptor : BitmapDescriptor | null) => void) {
                let icon = markerInfo.getString('icon')
                if (icon == null || icon.startsWith('http') == false) {
                    icon = 'https://a.amap.com/jsapi_demos/static/demo-center/icons/poi-marker-default.png'
                }
                let iconBase64 = markerInfo.getString('iconBase64')
                let iconBase64Bitmap : Bitmap | null = null
                if (iconBase64 != null) {
                    try {
                        iconBase64Bitmap = powuts.base64ToBitmap(iconBase64)
                    } catch (e) {
                        pluginLog(`buildMarkerBitmapDescriptor base64转bitmap失败:${e}`)
                    }
                }
                runImageIo(() => {
                    let bitmap : Bitmap | null = null
                    try {
                        if (iconBase64Bitmap != null) {
                            bitmap = iconBase64Bitmap
                        } else {
                            let file = new File(UTSAndroid.getUniActivity()!.getCacheDir(), icon.hashCode().toString())
                            if (file.exists()) {
                                bitmap = BitmapFactory.decodeFile(file.getAbsolutePath())
                            } else {
                                let stream = new URL(icon).openStream()
                                try {
                                    bitmap = BitmapFactory.decodeStream(stream)
                                } finally {
                                    stream.close()
                                }
                                if (bitmap != null) {
                                    let fos = new FileOutputStream(file)
                                    try {
                                        bitmap.compress(Bitmap.CompressFormat.PNG, 100, fos)
                                    } finally {
                                        fos.close()
                                    }
                                }
                            }
                        }
                    } catch (e) {
                        pluginLog(`buildMarkerBitmapDescriptor icon下载或解码失败:${e}`)
                    }
                    let iconWidth = markerInfo.getNumber('iconWidth')
                    let iconHeight = markerInfo.getNumber('iconHeight')
                    if (iconWidth != null && iconHeight != null && bitmap != null) {
                        try {
                            bitmap = Bitmap.createScaledBitmap(bitmap!, iconWidth.toInt(), iconHeight.toInt(), true)
                        } catch (e) {
                            pluginLog(`buildMarkerBitmapDescriptor icon缩放失败:${e}`)
                        }
                    }
                    let iconRadius = markerInfo.getNumber('iconRadius')
                    if (iconRadius != null && bitmap != null) {
                        try {
                            bitmap = powuts.getRoundedCornerBitmap(bitmap!, iconRadius.toInt())
                        } catch (e) {
                            pluginLog(`buildMarkerBitmapDescriptor 圆角处理失败:${e}`)
                        }
                    }
                    runInMain(() => {
                        if (markerInfo['callout'] == null) {
                            if (bitmap == null) {
                                cb(null)
                                return
                            }
                            let outputBitmap = bitmap!
                            let rotate = markerInfo.getNumber('rotate')
                            if (rotate != null) {
                                outputBitmap = rotateBitmap(outputBitmap, rotate.toFloat())
                            }
                            cb(BitmapDescriptorFactory.fromBitmap(outputBitmap))
                            return
                        }
                        let calloutObj = markerInfo['callout'] as UTSJSONObject
                        let calloutText = calloutObj.getString('content')
                        if (calloutText == null) {
                            calloutText = markerInfo.getString('title')
                        }
                        let imagesToLoad = 0
                        let leftIcon = calloutObj.getJSON('leftIcon')
                        let rightIcon = calloutObj.getJSON('rightIcon')
                        if (leftIcon != null && leftIcon.getString('url') != null) {
                            imagesToLoad++
                        }
                        if (rightIcon != null && rightIcon.getString('url') != null) {
                            imagesToLoad++
                        }
                        let contentLayout = new LinearLayout(UTSAndroid.getUniActivity()!)
                        contentLayout.setOrientation(LinearLayout.HORIZONTAL)
                        contentLayout.setGravity(Gravity.CENTER_VERTICAL)
                        let leftImageView : ImageView | null = null
                        let rightImageView : ImageView | null = null
                        let createDescriptor = () => {
                            let textView = new TextView(UTSAndroid.getUniActivity()!)
                            textView.setText(calloutText)
                            textView.setGravity(Gravity.CENTER_VERTICAL)
                            let textColor = calloutObj.getString('textColor')
                            if (textColor != null) {
                                textView.setTextColor(Color.parseColor(textColor))
                            }
                            let fontSize = calloutObj.getNumber('fontSize')
                            if (fontSize != null) {
                                textView.setTextSize(fontSize.toFloat())
                            }
                            let textAlign = calloutObj.getString('textAlign')
                            if (textAlign != null) {
                                textAlign = textAlign.toLowerCase()
                                if (textAlign == 'left') {
                                    textView.setTextAlignment(View.TEXT_ALIGNMENT_TEXT_START);
                                } else if (textAlign == 'center') {
                                    textView.setTextAlignment(View.TEXT_ALIGNMENT_CENTER);
                                } else if (textAlign == 'right') {
                                    textView.setTextAlignment(View.TEXT_ALIGNMENT_TEXT_END);
                                }
                            }
                            if (leftImageView != null) {
                                contentLayout.addView(leftImageView!)
                                let leftSpace = new View(UTSAndroid.getUniActivity()!)
                                let leftSpaceParams = new LinearLayout.LayoutParams(5, LinearLayout.LayoutParams.MATCH_PARENT)
                                leftSpace.setLayoutParams(leftSpaceParams)
                                contentLayout.addView(leftSpace)
                            }
                            contentLayout.addView(textView)
                            if (rightImageView != null) {
                                let rightSpace = new View(UTSAndroid.getUniActivity()!)
                                let rightSpaceParams = new LinearLayout.LayoutParams(5, LinearLayout.LayoutParams.MATCH_PARENT)
                                rightSpace.setLayoutParams(rightSpaceParams)
                                contentLayout.addView(rightSpace)
                                contentLayout.addView(rightImageView!)
                            }
                            let gradientDrawable = new GradientDrawable()
                            gradientDrawable.setShape(GradientDrawable.RECTANGLE)
                            let borderRadius = calloutObj.getNumber('borderRadius')
                            if (borderRadius != null) {
                                gradientDrawable.setCornerRadius(borderRadius.toFloat())
                            }
                            let borderWidth = calloutObj.getNumber('borderWidth')
                            let borderColor = calloutObj.getString('borderColor')
                            let bgColor = calloutObj.getString('bgColor')
                            let padding = calloutObj.getNumber('padding')
                            if (borderWidth != null && borderColor != null) {
                                gradientDrawable.setStroke(borderWidth.toInt(), Color.parseColor(borderColor))
                            }
                            if (bgColor != null) {
                                gradientDrawable.setColor(Color.parseColor(bgColor))
                            }
                            ViewCompat.setBackground(contentLayout, gradientDrawable);
                            if (padding != null) {
                                contentLayout.setPadding(padding.toInt(), padding.toInt(), padding.toInt(), padding.toInt());
                            }
                            let markerBit = new LinearLayout(UTSAndroid.getUniActivity()!)
                            markerBit.setOrientation(LinearLayout.VERTICAL)
                            markerBit.addView(contentLayout)
                            if (bitmap != null) {
                                let imageView = new ImageView(UTSAndroid.getUniActivity()!)
                                let rotatedBitmap = bitmap
                                let rotate = markerInfo.getNumber('rotate')
                                if (rotate != null) {
                                    rotatedBitmap = rotateBitmap(bitmap!, rotate.toFloat())
                                }
                                imageView.setImageBitmap(rotatedBitmap)
                                let space10 = new View(UTSAndroid.getUniActivity()!)
                                let params = new LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, 10);
                                space10.setLayoutParams(params)
                                markerBit.addView(space10)
                                markerBit.addView(imageView)
                            }
                            cb(this.bitmapDescriptorFromViewSnapshot(markerBit))
                        }
                        if (imagesToLoad == 0) {
                            createDescriptor()
                            return
                        }
                        let loadedImages = 0
                        let onImageLoaded = () => {
                            loadedImages++
                            if (loadedImages >= imagesToLoad) {
                                createDescriptor()
                            }
                        }
                        if (leftIcon != null) {
                            let leftIconUrl = leftIcon.getString('url')
                            let leftIconWidth = leftIcon.getNumber('width')
                            let leftIconHeight = leftIcon.getNumber('height')
                            if (leftIconUrl != null && leftIconWidth != null && leftIconHeight != null) {
                                leftImageView = new ImageView(UTSAndroid.getUniActivity()!)
                                let leftIconParams = new LinearLayout.LayoutParams(leftIconWidth.toInt(), leftIconHeight.toInt())
                                leftImageView!.setLayoutParams(leftIconParams)
                                leftImageView!.setScaleType(ImageView.ScaleType.FIT_CENTER)
                                let leftIconForLoad = leftIconUrl.startsWith('http') ? leftIconUrl : null
                                let leftIconBase64 = leftIconUrl.startsWith('http') ? null : leftIconUrl
                                bitmapFromUrlOrBase64(leftIconForLoad, leftIconBase64, leftIconWidth, leftIconHeight, (leftBitmap) => {
                                    if (leftBitmap != null && leftImageView != null) {
                                        leftImageView!.setImageBitmap(leftBitmap)
                                    }
                                    onImageLoaded()
                                })
                            }
                        }
                        if (rightIcon != null) {
                            let rightIconUrl = rightIcon.getString('url')
                            let rightIconWidth = rightIcon.getNumber('width')
                            let rightIconHeight = rightIcon.getNumber('height')
                            if (rightIconUrl != null && rightIconWidth != null && rightIconHeight != null) {
                                rightImageView = new ImageView(UTSAndroid.getUniActivity()!)
                                let rightIconParams = new LinearLayout.LayoutParams(rightIconWidth.toInt(), rightIconHeight.toInt())
                                rightImageView!.setLayoutParams(rightIconParams)
                                rightImageView!.setScaleType(ImageView.ScaleType.FIT_CENTER)
                                let rightIconForLoad = rightIconUrl.startsWith('http') ? rightIconUrl : null
                                let rightIconBase64 = rightIconUrl.startsWith('http') ? null : rightIconUrl
                                bitmapFromUrlOrBase64(rightIconForLoad, rightIconBase64, rightIconWidth, rightIconHeight, (rightBitmap) => {
                                    if (rightBitmap != null && rightImageView != null) {
                                        rightImageView!.setImageBitmap(rightBitmap)
                                    }
                                    onImageLoaded()
                                })
                            }
                        }
                    })
                })
            },
            updateMarkerCalloutContent(params : string) {
                let paramsObjArray = JSON.parseArray(params)
                if (paramsObjArray == null) {
                    pluginLog('错误，updateMarkerCalloutContent方法需要参数数组')
                    return
                }
                pluginLog(`插件层更新marker气泡内容:${params}`)
                for (let i = 0; i < paramsObjArray.length; i++) {
                    let paramsObj = paramsObjArray[i] as UTSJSONObject
                    let id = paramsObj.getString('id')
                    let content = paramsObj.getString('content')
                    if (id == null) {
                        pluginLog('错误，updateMarkerCalloutContent方法需要参数id')
                        continue
                    }
                    let markerInCache = this.markersCache.find((markerObj : Map<string, any>) : boolean => {
                        return markerObj.get('id') as string == id
                    })
                    if (markerInCache == null) {
                        pluginLog(`错误，updateMarkerCalloutContent找不到id为${id}的marker，请先addMarkers`)
                        continue
                    }
                    let markerInfo = markerInCache.get('info') as UTSJSONObject
                    let calloutObj = markerInfo.getJSON('callout')
                    if (calloutObj == null) {
                        let moveCalloutOnly = markerInfo.getBoolean('_moveCalloutOnly')
                        if (moveCalloutOnly == true) {
                            this.moveAnimationController?.updateCalloutContent(id, content == null ? '' : content)
                            continue
                        }
                        pluginLog(`错误，updateMarkerCalloutContent(${id}) 找不到callout配置`)
                        continue
                    }
                    calloutObj.set('content', content)
                    markerInfo.set('callout', calloutObj)
                    let moveIconOnly = markerInfo.getBoolean('_moveIconOnly')
                    if (moveIconOnly == true) {
                        this.moveAnimationController?.updateCalloutContent(id, content == null ? '' : content)
                        continue
                    }
                    if (this.updateCalloutMarkerIconInPlace(markerInCache, markerInfo)) {
                        continue
                    }
                    let marker = markerInCache.get('marker') as Marker
                    this.buildMarkerBitmapDescriptor(markerInfo, (bitmapDescriptor) => {
                        if (bitmapDescriptor == null) {
                            return
                        }
                        runInMain(() => {
                            marker.setIcon(bitmapDescriptor)
                        })
                    })
                }
            },
			removeTileOverlay(params:string){
				pluginLog('removeTileOverlay调用');
				let paramsObj = JSON.parseObject(params)
				if (paramsObj == null) {
					pluginLog('错误，removeTileOverlay方法需要参数')
					return
				}
				if (paramsObj['id'] == null) {
					pluginLog('错误，removeTileOverlay需要参数id')
					return
				}
				let id = paramsObj.getString('id')!
				runInMain(()=>{
					let tileOverlay = this.tileOverlayCache[id]
					if (tileOverlay != null) {
						tileOverlay.remove()
					}
				})
			},
			addTileOverlay(params:string){
				pluginLog('addTileOverlay调用');
				let paramsObj = JSON.parseObject(params)
				if (paramsObj == null) {
					pluginLog('错误，addTileOverlay方法需要参数')
					return
				}
				if (paramsObj['dir'] == null) {
					pluginLog('错误，addTileOverlay需要参数dir')
					return
				}
				if (paramsObj['width'] == null){
					pluginLog('错误，addTileOverlay需要参数width')
					return
				}
				if (paramsObj['id'] == null){
					pluginLog('错误，addTileOverlay需要参数id')
					return
				}
				let dir = paramsObj.getString('dir')!
				let width = paramsObj.getNumber('width')!.toInt()
				let tileOverLay = new LocalTileProvider(dir, width, UTSAndroid.getAppContext()!)
				
				runInMain(()=>{
					let aMap = this.$el!.getMap()
					let tileOption = new TileOverlayOptions()
					if(paramsObj['zIndex'] != null){
						let zIndex = paramsObj.getNumber('zIndex')!.toFloat()
						tileOption.zIndex(zIndex)
					}
					tileOption.tileProvider(tileOverLay)
					let tileOverlay = aMap.addTileOverlay(tileOption)
					this.tileOverlayCache.put(paramsObj.getString('id')!, tileOverlay)
					})

			},
			removeUrlTileOverlay(params:string){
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
				runInMain(()=>{
					let tileOverlay = this.tileOverlayCache[id]
					if (tileOverlay != null) {
						tileOverlay.remove()
						this.tileOverlayCache.delete(id)
					}
				})
			},
			addUrlTileOverlay(params:string){
				pluginLog('addUrlTileOverlay调用')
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
				let tileSize = paramsObj.getNumber('tileSize')
				if (tileSize == null) {
					tileSize = 256
				}
				let coordType = paramsObj.getString('coordType')
				runInMain(()=>{
					let oldTileOverlay = this.tileOverlayCache[id]
					if (oldTileOverlay != null) {
						oldTileOverlay.remove()
					}
					let aMap = this.$el!.getMap()
					let tileOption = new TileOverlayOptions()
					let zIndex = paramsObj.getNumber('zIndex')
					if(zIndex != null){
						tileOption.zIndex(zIndex.toFloat())
					}
					let visible = paramsObj.getBoolean('visible')
					if (visible != null) {
						tileOption.visible(visible)
					}
					tileOption.tileProvider(new UrlTemplateTileProvider(urlTemplate, tileSize!.toInt(), coordType))
					let tileOverlay = aMap.addTileOverlay(tileOption)
					this.tileOverlayCache.put(id, tileOverlay)
				})
			},
			changeCameraDegree(params: string){
				pluginLog('调整相机倾斜角度');
                let paramsObj = JSON.parseObject(params)
            	if (paramsObj == null) {
            		pluginLog('错误，changeCameraDegree方法需要参数')
            		return
            	}
				if (paramsObj['degree'] == null) {
					pluginLog('错误，changeCameraDegree需要参数 degree');
					return
				}
				let degree = paramsObj.getNumber('degree')
				pluginLog(`插件层调整相机到${degree}度`);
				runInMain(() => {
				    let cameraUpdate = CameraUpdateFactory.changeTilt(degree!.toFloat())
				    let aMap = this.$el!.getMap()
				    aMap.animateCamera(cameraUpdate)
				})
			},
			hideLogo(){
				pluginLog('hideLogo调用');
                let aMap = this.$el!.getMap()
				let uisettings = aMap.getUiSettings();
				uisettings.setLogoBottomMargin(-100);
			},
            getLngLatByScreenPoint(params: string){
            	pluginLog(`getLngLatByScreenPoint 调用`)
            	if (params == null) {
            		pluginLog('错误，getLngLatByScreenPoint方法需要参数')
            		return
            	}
                let paramsObjList = JSON.parseArray(params)
                if (paramsObjList == null){
                    pluginLog('错误，getLngLatByScreenPoint方法需要传入一个数组参数')
                    return
                }
                let aMap = this.$el!.getMap()
                for (let index = 0; index < paramsObjList.length; index++){
                    let paramsObj = paramsObjList[index] as UTSJSONObject
                    if (paramsObj == null) {
                    	pluginLog('错误，getLngLatByScreenPoint方法入参错误')
                    	return
                    }
                    if (paramsObj['x'] == null || paramsObj['y'] == null) {
                    	pluginLog('错误，getLngLatByScreenPoint方法需要参数lat和lng')
                    	return
                    }
                    let x = paramsObj.getNumber('x')!.toInt()
                    let y = paramsObj.getNumber('y')!.toInt()
                    let screenPoint = new Point(x, y)
                    let point = aMap.getProjection().fromScreenLocation(screenPoint)
                    paramsObj.set('lat', point.latitude)
                    paramsObj.set('lng', point.longitude)
                }
            	
            	let res = JSON.stringify(paramsObjList)
            	runInMain(()=>{
            		this.$emit("latLngByscreenPointRes", res)
            	})
            },
			getScreenPointByLngLat(params: string){
				pluginLog(`getScreenPointByLngLat 调用`)
				if (params == null) {
					pluginLog('错误，getScreenPointByLngLat方法需要参数')
					return
				}
                let paramsObjList = JSON.parseArray(params)
                if (paramsObjList == null){
                    pluginLog('错误，getScreenPointByLngLat方法需要传入一个数组参数')
                    return
                }
                let aMap = this.$el!.getMap()
                for (let index = 0; index < paramsObjList.length; index++){
                    let paramsObj = paramsObjList[index] as UTSJSONObject
                    if (paramsObj == null) {
                    	pluginLog('错误，getScreenPointByLngLat方法需要参数')
                    	return
                    }
                    if (paramsObj['lat'] == null || paramsObj['lng'] == null) {
                    	pluginLog('错误，getScreenPointByLngLat方法需要参数lat和lng')
                    	return
                    }
                    let lat = paramsObj.getNumber('lat')!.toDouble()
                    let lon = paramsObj.getNumber('lng')!.toDouble()
                    let latLng = new LatLng(lat.toDouble(), lon.toDouble())
                    let point = aMap.getProjection().toScreenLocation(latLng)
                    paramsObj.set('x', point.x)
                    paramsObj.set('y', point.y)
                }
				
				let res = JSON.stringify(paramsObjList)
				runInMain(()=>{
					this.$emit("screenPointByLngLatRes", res)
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
				if(paramsObj!['id'] == null){
					pluginLog('错误，showHeatMap方法需要参数id')
					return
				}
                let pointsArray = paramsObj!.getArray('points')! as Array<UTSJSONObject>
                let nodeList = new Array<WeightedLatLng>()
                for (let i = 0; i < pointsArray.length; i++) {
                    let pointsObj = pointsArray[i] as UTSJSONObject
                    let intensity = 1.0 as Double
                    if (pointsObj['intensity'] != null) {
                        intensity = pointsObj.getNumber('intensity')!.toDouble()
                    }
                    if (pointsObj['lat'] == null || pointsObj['lng'] == null) {
                        pluginLog(`第${i}个参数经纬度是0，跳过`)
                        continue
                    }
                    let lat = pointsObj.getNumber('lat')!.toDouble()
                    let lng = pointsObj.getNumber('lng')!.toDouble()
                    let latLng = new LatLng(lat, lng)
                    let weightedLatLng = new WeightedLatLng(latLng, intensity)
                    nodeList.add(weightedLatLng)
                }
                let gradient = paramsObj!.getJSON('gradient')!
                if (gradient['colors'] == null || gradient['startPoints'] == null) {
                    pluginLog('错误，gradient需要参数colors和startPoints')
                    return
                }
                let colorsInput = gradient.getArray('colors')! as Array<string>
                let startPointsInput = gradient.getArray('startPoints')! as Array<number>
                if (colorsInput.length != startPointsInput.length) {
                    pluginLog('错误，gradient参数colors和startPoints长度不一致')
                    return
                }
                let colors = new Array<Int>()
                let startPoints = new Array<Float>()
                for (let i = 0; i < colorsInput.length; i++) {
                    let color = colorsInput[i] as String
                    let startPoint = startPointsInput[i].toFloat()
                    let colorInt = Color.parseColor(color)
                    colors.push(colorInt)
                    startPoints.push(startPoint)
                }
                let colorsIntNativeArray = colors.toIntArray()
                let startPointsIntNativeArray = startPoints.toFloatArray()

                let gradientInfo = new Gradient(colorsIntNativeArray, startPointsIntNativeArray)
                let builder = new HeatmapTileProvider.Builder();
                builder.weightedData(nodeList) // 设置热力图绘制的数据
                builder.gradient(gradientInfo); // 设置热力图渐变，有默认值 DEFAULT_GRADIENT，可不设置该接口
                let tileOverlayOptions = new TileOverlayOptions();
                tileOverlayOptions.tileProvider(builder.build()); // 设置瓦片图层的提供者
				runInMain(()=>{
					let aMap = this.$el!.getMap()
					let heatMap = aMap.addTileOverlay(tileOverlayOptions);
					let id = paramsObj!.getString('id')!
					this.heatMapLayers.put(id, heatMap)
				})
                
            },
            removeHeatMap(params:string) {
				pluginLog(`removeHeatMap调用`);
				let paramsObj = JSON.parseObject(params)
				if (paramsObj == null) {
					pluginLog(`没传参数，移除所有热力图层`);
				}else{
					let id = paramsObj.getString('id')
					if(id != null){
						runInMain(()=>{
							let heatMap = this.heatMapLayers[id]
							if(heatMap != null){
								pluginLog(`移除 id=${id}的热力图层`)
									heatMap.remove()
								return
							}
						})
					}
				}
				
				pluginLog(`移除所有热力图层${this.heatMapLayers.size}`);
				runInMain(()=>{
					this.heatMapLayers.forEach((heatMap: TileOverlay, key: string, map: Map<string, TileOverlay>) => {
						pluginLog(`移除 id=${key}的热力图层`)
						heatMap.remove()
					})
				})
            },
            setMyLocationIcon(params : string) {
                pluginLog(`setMyLocationIcon调用 ${params}`);
                let paramsObj = JSON.parseObject(params)
                if (paramsObj == null) {
                    pluginLog('错误，setMyLocationIcon方法需要参数')
                    return
                }
                let aMap = this.$el!.getMap()
                let icon = paramsObj.getString('icon')
                let iconBase64 = paramsObj.getString('iconBase64')
                let myLocationStyle = aMap.getMyLocationStyle()
                let locationType = myLocationStyle != null ? myLocationStyle.getMyLocationType() : MyLocationStyle.LOCATION_TYPE_LOCATION_ROTATE_NO_CENTER
                if (locationType != MyLocationStyle.LOCATION_TYPE_LOCATION_ROTATE && locationType != MyLocationStyle.LOCATION_TYPE_LOCATION_ROTATE_NO_CENTER) {
                    locationType = MyLocationStyle.LOCATION_TYPE_LOCATION_ROTATE_NO_CENTER
                }
                if (icon == null && iconBase64 == null) {
                    pluginLog('参数为空,恢复默认图标')
                    let customLocationStyle = new MyLocationStyle()
                    customLocationStyle.interval(2000)
                    customLocationStyle.myLocationType(locationType)
                    aMap.setMyLocationStyle(customLocationStyle)
                    aMap.setMyLocationEnabled(true)
                    return
                }
                bitmapDescriptorFromUrlOrBase64(icon, iconBase64, (bitmapDescriptor) => {
                    pluginLog('获取到了自定义的自身位置图片');
                    if (bitmapDescriptor == null) {
                        pluginLog('获取自定义的自身位置图片失败')
                        return
                    }
                    let anchorX = 0.5
                    let anchorY = 0.5
                    let customLocationStyle = new MyLocationStyle()
                    customLocationStyle.interval(2000)
                    customLocationStyle.myLocationIcon(bitmapDescriptor)
                    customLocationStyle.myLocationType(locationType)
                    customLocationStyle.anchor(anchorX.toFloat(), anchorY.toFloat())
                    aMap.setMyLocationStyle(customLocationStyle)
                    aMap.setMyLocationEnabled(true)
                })

            },
            mapScreenshot() {
                let aMap = this.$el!.getMap()
                pluginLog('getMapScreenShot')
                aMap.getMapScreenShot(screenshotListener)
            },
            changeLanguage(params : string) {
                pluginLog('设置地图语言', params)
                let paramsObj = JSON.parseObject(params)
                if (paramsObj == null) {
                    pluginLog('错误，changeLanguage方法需要参数')
                    return
                }
                let switchToLanguage = paramsObj.getString('switchToLanguage')
                if (switchToLanguage == null) {
                    pluginLog('错误，changeLanguage方法需要参数switchToLanguage')
                    return
                }

                let aMap = this.$el!.getMap()
                if (switchToLanguage == '中') {
                    aMap.setMapLanguage('zh_cn')
                } else {
                    aMap.setMapLanguage('en')
                }
            },
            addMoveAnimation(params : string) {
                pluginLog('设置点位平滑移动：', params)
                let controller = this.moveAnimationController
                if (controller == null && this.$el != null) {
                    controller = new PowAmapAllMoveAnimationController(this.$el!.getMap())
                    this.moveAnimationController = controller
                }
                let paramsObj = JSON.parseObject(params)
                let moveMarkerId = paramsObj?.getString('id')
                if (moveMarkerId != null) {
                    runInMain(() => {
                        let oldMarkerIndex = -1
                        this.markersCache.some((markerObj : Map<string, any>, index : number) : boolean => {
                            if (markerObj.get('id') as string == moveMarkerId) {
                                oldMarkerIndex = index
                                let markerToRemove = markerObj.get('marker') as Marker
                                markerToRemove.remove()
                                return true
                            }
                            return false
                        })
                        if (oldMarkerIndex != -1) {
                            this.markersCache.splice(oldMarkerIndex, 1)
                        }
                    })
                }
                controller?.addMoveAnimation(params)
            },
            setMapType(params : string) {
                pluginLog('设置地图图层类型：', params)
                let paramsObj = JSON.parseObject(params)
                if (paramsObj == null) {
                    pluginLog('错误，setMapType方法需要参数')
                    return
                }
                let mapType = paramsObj.getString('mapType')
                if (mapType == null) {
                    pluginLog('错误，setMapType方法需要参数mapType')
                    return
                }
                let aMap = this.$el!.getMap()
                if (mapType.toLowerCase() == 'normal') {
                    aMap.setMapType(AMap.MAP_TYPE_NORMAL);
                } else if (mapType.toLowerCase() == 'navi') {
                    aMap.setMapType(AMap.MAP_TYPE_NAVI);
                } else if (mapType.toLowerCase() == 'satellite') {
                    aMap.setMapType(AMap.MAP_TYPE_SATELLITE);
                } else if (mapType.toLowerCase() == 'night') {
                    aMap.setMapType(AMap.MAP_TYPE_NIGHT);
                } else if (mapType.toLowerCase() == 'bus') {
                    aMap.setMapType(AMap.MAP_TYPE_BUS);
                } else if (mapType.toLowerCase() == 'navinight') {
                    aMap.setMapType(AMap.MAP_TYPE_NAVI_NIGHT);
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
					let aMap = this.$el!.getMap()
					let options = new CustomMapStyleOptions()
					options.setEnable(enable)
					if (styleId != null) {
						options.setStyleId(styleId)
					}
					if (styleDataPath != null) {
						options.setStyleDataPath(styleDataPath)
					}
					if (styleExtraPath != null) {
						options.setStyleExtraPath(styleExtraPath)
					}
					if (styleTexturePath != null) {
						options.setStyleTexturePath(styleTexturePath)
					}
					aMap.setCustomMapStyle(options)
				})
			},
            showScaleSize(show : boolean) {
                pluginLog(`设置是否展示比例尺：${show}`)
                runInMain(() => {
                    let aMap = this.$el!.getMap()
                    let uiSettings = aMap.getUiSettings()
                    uiSettings.setScaleControlsEnabled(show)
                })
            },
            setVisibleIncludeMarkers(params : string) {
                pluginLog('缩放地图范围')
                let mapRectObj = JSON.parseObject(params)
                if (mapRectObj == null) {
                    pluginLog('错误，setVisibleIncludeMarkers方法需要参数')
                    return
                }
                pluginLog('读取参数');
                let paddingLeft = mapRectObj.getNumber('paddingLeft')
                let paddingRight = mapRectObj.getNumber('paddingRight')
                let paddingTop = mapRectObj.getNumber('paddingTop')
                let paddingBottom = mapRectObj.getNumber('paddingBottom')
                let markers = mapRectObj.getArray('markers') as Array<UTSJSONObject>
                if (markers == null) {
                    pluginLog('错误，drawPolygon需要传入markers参数');
                    return
                }
                let animated = mapRectObj.getBoolean('animated')
                if (animated == null) {
                    animated = false
                }
                pluginLog('读取到edge，开始读取markers');
                let latlngBounds = new LatLngBounds.Builder()
                for (let index = 0; index < markers.length; index++) {
                    let oneMarker = markers[index]
                    let markerId = oneMarker.getString('id')
                    this.markersCache.some((marker : Map<string, any>, index : number) : boolean => {
                        if (marker.get('id') as string == markerId) {
                            let markerInfo = marker.get('info') as UTSJSONObject
                            let lat = markerInfo.getNumber('lat')!.toDouble()
                            let lng = markerInfo.getNumber('lng')!.toDouble()
                            latlngBounds.include(new LatLng(lat, lng))
                            pluginLog(`找到id为${marker.get('id')}的marker，id是:${markerId}`)
                            return true
                        } else {
                            return false
                        }
                    })
                }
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
                runInMain(() => {
                    let cameraUpdater = CameraUpdateFactory.newLatLngBoundsRect(latlngBounds.build(), paddingLeft.toInt(), paddingRight.toInt(), paddingTop.toInt(), paddingBottom.toInt())
                    let aMap = this.$el!.getMap()
                    if (animated == true) {
                        aMap.animateCamera(cameraUpdater)
                    } else {
                        aMap.moveCamera(cameraUpdater)
                    }
                })

            },
            drawCircle(params : string) {
                pluginLog('绘制圆')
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
                let lat = circleObj.getNumber('lat')
                let lng = circleObj.getNumber('lng')
                let radius = circleObj.getNumber('radius')
                if (lat == null || lng == null || radius == null) {
                    pluginLog('错误，drawCircle需要传入lat, lng, radius参数')
                    return
                }
                let circleOptions = new CircleOptions()
                let center = new LatLng(lat.toDouble(), lng.toDouble())
                circleOptions.center(center)
                circleOptions.radius(radius.toDouble())
                let lineWidth = circleObj.getNumber('lineWidth')
                if (lineWidth != null) {
                    circleOptions.strokeWidth(lineWidth.toFloat())
                }
                let fillColor = circleObj.getString('fillColor')
                if (fillColor != null) {
                    circleOptions.fillColor(Color.parseColor(fillColor))
                }
                let strokeColor = circleObj.getString('strokeColor')
                if (strokeColor != null) {
                    circleOptions.strokeColor(Color.parseColor(strokeColor))
                }
				
				let zIndex = circleObj.getNumber('zIndex')
				if(zIndex != null){
					circleOptions.zIndex(zIndex.toFloat())
				}
                runInMain(() => {
                    let aMap = this.$el!.getMap()
                    let circle = aMap.addCircle(circleOptions)
                    let circleInCache = new Map<string, any>()
                    circleInCache.set('id', id)
                    circleInCache.set('circle', circle)
                    circleInCache.set('info', circleObj)
                    this.circlesCache.push(circleInCache)
                })

            },
            removeCircle(params : string) {
                pluginLog('删除圆')
                let circleObj = JSON.parseObject(params)
                if (circleObj == null) {
                    pluginLog('错误，removeCircle方法需要参数')
                    return
                }
                let idToRemove = circleObj.getString('id')
                if (idToRemove == null) {
                    pluginLog('错误，removeCircle方法需要id参数')
                    return
                }
                runInMain(() => {
                    let indexToRemove = -1
                    for (let index = 0; index < this.circlesCache.length; index++) {
                        let circleInCache = this.circlesCache[index]
                        let circleIdInCache = circleInCache.get('id') as string
                        if (circleIdInCache == idToRemove) {
                            pluginLog(`找到并删除指定id的圆：${idToRemove}`)
                            let circle = circleInCache.get('circle') as Circle
                            circle.remove()
                            indexToRemove = index
                            break
                        }
                    }
                    if (indexToRemove != -1) {
                        this.circlesCache.splice(indexToRemove, 1)
                    }
                })
            },
            removeAllCircles() {
                pluginLog('删除所有圆')
                runInMain(() => {
                    circlesCache.forEach(circleInCache => {
                        let circle = circleInCache.get('circle') as Circle
                        if (circle != null) {
                            circle.remove()
                        }
                    })
                    this.circlesCache.clear()
                })
            },
            drawPolygon(params : string) {
                pluginLog('绘制多边形')
                let polygonObj = JSON.parseObject(params)
                if (polygonObj == null) {
                    pluginLog('错误，drawPolygon方法需要参数')
                    return
                }

                let id = polygonObj.getString('id')
                if (id == null) {
                    pluginLog('错误，drawPolygon方法需要id参数')
                    return
                }
                pluginLog(`插件层添加多边形:${params}`)
                let points = polygonObj.getArray('points') as string[]
                if (points == null) {
                    pluginLog('错误，line需要传入points参数');
                    return
                }
                let latlngs = new Array<LatLng>()
                for (let i = 0; i < points.length; i++) {
                    let lnglatStr = points[i]
                    let lng = parseFloat(lnglatStr.split(',')[0]).toDouble()
                    let lat = parseFloat(lnglatStr.split(',')[1]).toDouble()
                    let pointLatlng = new LatLng(lat, lng)
                    latlngs.push(pointLatlng)
                    pluginLog(`添加多边形边界点：(${lng},${lat})`)
                }
                let polygonOptions = new PolygonOptions()
                polygonOptions.addAll(latlngs)
                let linewidth = polygonObj.getNumber('lineWidth')
                if (linewidth != null) {
                    polygonOptions.strokeWidth(linewidth.toFloat())
                    pluginLog(`设置线宽：${linewidth}`);
                }
                let strokeColor = polygonObj.getString('strokeColor')
                if (strokeColor != null) {
                    polygonOptions.strokeColor(Color.parseColor(strokeColor))
                }
                let fillColor = polygonObj.getString('fillColor')
                if (fillColor != null) {
                    polygonOptions.fillColor(Color.parseColor(fillColor))
                }
				let zIndex = polygonObj.getNumber('zIndex')
				if(zIndex != null){
					polygonOptions.zIndex(zIndex.toFloat())
				}
                runInMain(() => {
                    for (let index = 0; index < this.polygonsCache.length; index++) {
                        let polygonInCache = this.polygonsCache[index]
                        let polygonIdInCache = polygonInCache.get('id') as string
                        if (polygonIdInCache == id) {
                            let polygon = polygonInCache.get('polygon') as Polygon
                            polygon.setPoints(latlngs)
                            polygonInCache.set('info', polygonObj)
                            return
                        }
                    }
                    let aMap = this.$el!.getMap()
                    let polygon = aMap.addPolygon(polygonOptions)
                    let polygonInCache = new Map<string, any>()
                    polygonInCache.set('id', id)
                    polygonInCache.set('polygon', polygon)
                    polygonInCache.set('info', polygonObj)
                    this.polygonsCache.push(polygonInCache)
                })
            },
            updatePolygonPoints(params : string) {
                pluginLog('更新多边形端点')
                let polygonObj = JSON.parseObject(params)
                if (polygonObj == null) {
                    pluginLog('错误，updatePolygonPoints方法需要参数')
                    return
                }
                let id = polygonObj.getString('id')
                if (id == null) {
                    pluginLog('错误，updatePolygonPoints方法需要id参数')
                    return
                }
                let points = polygonObj.getArray('points') as string[]
                if (points == null) {
                    pluginLog('错误，updatePolygonPoints需要传入points参数')
                    return
                }
                let latlngs = new Array<LatLng>()
                for (let i = 0; i < points.length; i++) {
                    let lnglatStr = points[i]
                    let lng = parseFloat(lnglatStr.split(',')[0]).toDouble()
                    let lat = parseFloat(lnglatStr.split(',')[1]).toDouble()
                    latlngs.push(new LatLng(lat, lng))
                }
                runInMain(() => {
                    for (let index = 0; index < this.polygonsCache.length; index++) {
                        let polygonInCache = this.polygonsCache[index]
                        let polygonIdInCache = polygonInCache.get('id') as string
                        if (polygonIdInCache == id) {
                            let polygon = polygonInCache.get('polygon') as Polygon
                            polygon.setPoints(latlngs)
                            polygonInCache.set('info', polygonObj)
                            break
                        }
                    }
                })
            },
            removePolygon(params : string) {
                pluginLog('删除多边形')
                let polygonObj = JSON.parseObject(params)
                if (polygonObj == null) {
                    pluginLog('错误，removePolygon方法需要参数')
                    return
                }
                let idToRemove = polygonObj.getString('id')
                if (idToRemove == null) {
                    pluginLog('错误，removePolygon方法需要id参数')
                    return
                }
                runInMain(() => {
                    let indexToRemove = -1
                    for (let index = 0; index < this.polygonsCache.length; index++) {
                        let polygonInCache = this.polygonsCache[index]
                        let polygonIdInCache = polygonInCache.get('id') as string
                        if (polygonIdInCache == idToRemove) {
                            pluginLog(`找到并删除指定id的多边形：${idToRemove}`)
                            let polygon = polygonInCache.get('polygon') as Polygon
                            polygon.remove()
                            indexToRemove = index
                            break
                        }
                    }
                    if (indexToRemove != -1) {
                        this.polygonsCache.splice(indexToRemove, 1)
                    }
                })

            },
            removeAllPolygons() {
                pluginLog('删除所有多边形')
                runInMain(() => {
                    this.polygonsCache.forEach(polygonInCache => {
                        let polygon = polygonInCache.get('polygon') as Polygon
                        if (polygon != null) {
                            polygon.remove()
                        }
                    })
                    this.polygonsCache.clear()
                })
            },
            removeAllPolylines() {
                pluginLog('删除所有折线')
                runInMain(() => {
                    this.moveAnimationController?.removeAllPolylines()
                    this.polylinesCache.forEach(polylineInCache => {
                        let polyline = polylineInCache.get('polyline') as Polyline
                        if (polyline != null) {
                            polyline.remove()
                        }
                    })
                    this.polylinesCache.clear()
                })
            },
            removePolyline(params : string) {
                let lineObj = JSON.parseObject(params)
                if (lineObj == null) {
                    pluginLog('错误，removePolyline方法需要line参数')
                    return
                }
                let idToRemove = lineObj.getString('id')
                if (idToRemove == null) {
                    pluginLog('错误，removePolyline方法需要id参数')
                    return
                }
                this.moveAnimationController?.removePolyline(idToRemove)
                runInMain(() => {
                    let indexOfLineToRemove = -1
                    for (let index = 0; index < this.polylinesCache.length; index++) {
                        let lineInCache = this.polylinesCache[index]
                        let lineIdInCache = lineInCache.get('id') as string
                        if (lineIdInCache == idToRemove) {
                            pluginLog(`找到并删除指定id的折线：${idToRemove}`);
                            let polyline = lineInCache.get('polyline') as Polyline
                            polyline.remove()
                            indexOfLineToRemove = index
                            break
                        }
                    }
                    if (indexOfLineToRemove != -1) {
                        this.polylinesCache.splice(indexOfLineToRemove, 1)
                    }
                })
            },
            drawPolyline(params : string) {
                let lineObj = JSON.parseObject(params)
                if (lineObj == null) {
                    pluginLog('错误，drawPolyline方法需要line参数')
                    return
                }

                let id = lineObj.getString('id')
                if (id == null) {
                    pluginLog('错误，drawPolyline方法需要id参数')
                    return
                }
                pluginLog(`插件层添加折线:${params}`)
                let controller = this.moveAnimationController
                if (controller == null && this.$el != null) {
                    controller = new PowAmapAllMoveAnimationController(this.$el!.getMap())
                    this.moveAnimationController = controller
                }
                controller?.drawPolyline(params)
                return
            },
            updatePolylinePoints(params : string) {
                let lineObj = JSON.parseObject(params)
                if (lineObj == null) {
                    pluginLog('错误，updatePolylinePoints方法需要line参数')
                    return
                }
                let id = lineObj.getString('id')
                if (id == null) {
                    pluginLog('错误，updatePolylinePoints方法需要id参数')
                    return
                }
                let controller = this.moveAnimationController
                if (controller == null) {
                    pluginLog(`错误，未找到需要更新的折线控制器，id:${id}`)
                    return
                }
                controller.updatePolylinePoints(params)
            },
            setMinAndZoomLevel(params : string) {
                let paramsObj = JSON.parseObject(params)
                if (paramsObj == null) {
                    pluginLog('错误，setMinAndZoomLevel方法需要min或者max参数')
                    return
                }
                let min = paramsObj.getNumber('min')
                let max = paramsObj.getNumber('max')
                if (max == null && min == null) {
                    pluginLog('错误，setMinAndZoomLevel方法需要min或者max参数');
                    return
                }
                pluginLog(`插件层设置允许缩放的范围：${min?.toFloat()}-${max?.toFloat()}`);
                runInMain(() => {
                    let aMap = this.$el!.getMap()
                    if (min != null) {
                        aMap.setMinZoomLevel(min.toFloat())
                    }
                    if (max != null) {
                        aMap.setMaxZoomLevel(max.toFloat())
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
                runInMain(() => {
                    for (let i = 0; i < paramsObjArray.length; i++) {
                        let markerIndexToRemove = -1
                        let paramsObj = paramsObjArray[i] as UTSJSONObject
                        this.markersCache.some((markerObj : Map<string, any>, index : number) : boolean => {
                            if (markerObj.get('id') as string == paramsObj.getString('id')) {
                                markerIndexToRemove = index
                                let markerToRemove = markerObj.get('marker') as Marker
                                markerToRemove.remove()
                                pluginLog(`找到id为${markerObj.get('id')}的marker，index是:${index}`)
                                return true
                            } else {
                                return false
                            }
                        })
                        pluginLog(`删除index是${markerIndexToRemove}的marker`)
                        if (markerIndexToRemove != -1) {
                            this.markersCache.splice(markerIndexToRemove, 1)
                        }
                        let markerId = paramsObj.getString('id')
                        if (markerId != null) {
                            this.moveAnimationController?.removeMarker(markerId)
                        }
                    }
                })
            },
            removeAllMarkers() {
                pluginLog(`删除所有markers`);
                runInMain(() => {
                    this.moveAnimationController?.removeAll()
                    for (let index = 0; index < this.markersCache.length; index++) {
                        let markerInCahce = this.markersCache[index]
                        let marker = markerInCahce['marker'] as Marker
                        marker.remove()
                    }
                    this.markersCache.clear()
                })
            },
            moveMarkerPosition(params : string) {
                let paramsObjArray = JSON.parseArray(params)
                if (paramsObjArray == null) {
                    pluginLog('错误，moveMarkerPosition方法需要参数数组')
                    return
                }
                pluginLog(`插件层移动marker位置:${params}`)
                runInMain(() => {
                    for (let i = 0; i < paramsObjArray.length; i++) {
                        let paramsObj = paramsObjArray[i] as UTSJSONObject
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
                        let markerIndex = -1
                        let markerInCache = this.markersCache.find((markerObj : Map<string, any>) : boolean => {
                            markerIndex++
                            return markerObj.get('id') as string == id
                        })
                        if (markerInCache == null) {
                            pluginLog(`错误，moveMarkerPosition找不到id为${id}的marker，请先addMarkers`)
                            continue
                        }
                        let markerInfo = markerInCache.get('info') as UTSJSONObject
                        markerInfo.set('lat', lat)
                        markerInfo.set('lng', lng)
                        let rotate = paramsObj.getNumber('rotate')
                        if (rotate != null) {
                            markerInfo.set('rotate', rotate)
                        }
                        if (rotate != null) {
                            if (markerInfo['callout'] == null) {
                                this.updateSimpleMarkerIconInPlace(markerInCache, markerInfo)
                                continue
                            }
                            this.refreshMarkerWithLatestInfo(markerIndex, markerInfo)
                            continue
                        }
                        let marker = markerInCache.get('marker') as Marker
                        let latLng = new LatLng(lat.toDouble(), lng.toDouble())
                        marker.setPosition(latLng)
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
                    for (let i = 0; i < paramsObjArray.length; i++) {
                        let paramsObj = paramsObjArray[i] as UTSJSONObject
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
                        let markerIndex = -1
                        let markerInCache = this.markersCache.find((markerObj : Map<string, any>) : boolean => {
                            markerIndex++
                            return markerObj.get('id') as string == id
                        })
                        if (markerInCache == null) {
                            pluginLog(`错误，changeMarker找不到id为${id}的marker，请先addMarkers`)
                            continue
                        }
                        let markerInfo = markerInCache.get('info') as UTSJSONObject
                        this.applyMarkerInfoPatch(markerInfo, paramsObj)
                        this.refreshMarkerWithLatestInfo(markerIndex, markerInfo)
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
                    for (let i = 0; i < paramsObjArray.length; i++) {
                        let paramsObj = paramsObjArray[i] as UTSJSONObject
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
                        let markerIndex = -1
                        let markerInCache = this.markersCache.find((markerObj : Map<string, any>) : boolean => {
                            markerIndex++
                            return markerObj.get('id') as string == id
                        })
                        if (markerInCache == null) {
                            pluginLog(`错误，changeMarkerRotate找不到id为${id}的marker，请先addMarkers`)
                            continue
                        }
                        let markerInfo = markerInCache.get('info') as UTSJSONObject
                        markerInfo.set('rotate', rotate)
                        if (markerInfo['callout'] == null) {
                            this.updateSimpleMarkerIconInPlace(markerInCache, markerInfo)
                            continue
                        }
                        this.refreshMarkerWithLatestInfo(markerIndex, markerInfo)
                    }
                })
            },
            addMarkersWithHorizontalCallout(params : string) {
                let paramsObjArray = JSON.parseArray(params)
                if (paramsObjArray == null) {
                    pluginLog('错误，addMarkersWithHorizontalCallout方法需要参数')
                    return
                }
                pluginLog(`插件层添加marker并附带右边文字:${params}`)
                for (let i = 0; i < paramsObjArray.length; i++) {
                    let paramsObj = paramsObjArray[i] as UTSJSONObject
                    let leftTitle = paramsObj.getString('leftTitle')
                    let rightTitle = paramsObj.getString('rightTitle')
                    let lat = paramsObj.getNumber('lat')
                    let lng = paramsObj.getNumber('lng')
                    let id = paramsObj.getString('id')
                    let leftHeight = paramsObj.getNumber('height')
                    let leftTitleBase64 = paramsObj.getString('leftTitleBase64')
                    if (leftTitle == null) {
                        leftTitle = ''
                    }
                    if (rightTitle == null) {
                        rightTitle = ''
                    }
                    if (lat == null) {
                        pluginLog('错误，addMarkersWithHorizontalCallout 方法需要lat参数，数字类型')
                        return
                    }
                    if (lng == null) {
                        pluginLog('错误，addMarkersWithHorizontalCallout 方法需要lng参数，数字类型')
                        return
                    }
                    if (id == null) {
                        pluginLog('错误，addMarkersWithHorizontalCallout 方法需要id参数')
                        return
                    }
                    if (leftHeight == null) {
                        leftHeight = 90
                        return
                    }
                    let latLng = new LatLng(lat.toDouble(), lng.toDouble())
                    let markerOption = new MarkerOptions().position(latLng).title(leftTitle).snippet(rightTitle)
					
					let zIndex = paramsObj.getNumber('zIndex')
					if(zIndex != null){
						markerOption.zIndex(zIndex.toFloat())
					}
                    let aMap = this.$el!.getMap()

                    // 展示气泡
                    let markerBit = new LinearLayout(UTSAndroid.getUniActivity()!)
                    markerBit.setGravity(Gravity.CENTER_VERTICAL);
                    if (leftTitleBase64 != null) {
                        let iconBase64Bitmap : Bitmap | null = null
                        if (leftTitleBase64 != null) {
                            iconBase64Bitmap = powuts.base64ToBitmap(leftTitleBase64)
                        }
                        pluginLog(`转出来的base64是否为空:${iconBase64Bitmap == null}`)
                        if (iconBase64Bitmap == null) {
                            return
                        }
                        pluginLog(`icon图片转成宽${leftHeight}px,高${leftHeight}px`)
                        iconBase64Bitmap = Bitmap.createScaledBitmap(iconBase64Bitmap!, leftHeight.toInt(), leftHeight.toInt(), true)
                        let imageView = new ImageView(UTSAndroid.getUniActivity()!)
                        imageView.setImageBitmap(iconBase64Bitmap)
                        markerBit.addView(imageView)
                    } else {
                        let leftTextView = new TextView(UTSAndroid.getUniActivity()!)
                        markerBit.addView(leftTextView)
                        markerBit.setOrientation(LinearLayout.HORIZONTAL)
                        pluginLog('自定义横向callout,id:' + id)
                        leftTextView.setText(leftTitle)
                        leftTextView.setHeight(leftHeight.toInt())
                        leftTextView.setWidth(leftHeight.toInt())
                        let leftFontColor = paramsObj.getString('leftFontColor')
                        if (leftFontColor != null) {
                            leftTextView.setTextColor(Color.parseColor(leftFontColor))
                        }
                        let leftFontSize = paramsObj.getNumber('leftFontSize')
                        if (leftFontSize != null) {
                            leftTextView.setTextSize(leftFontSize.toFloat())
                        }
                        leftTextView.setGravity(Gravity.CENTER)
                        leftTextView.setTextAlignment(View.TEXT_ALIGNMENT_CENTER);
                        let gradientDrawable = new GradientDrawable()
                        gradientDrawable.setShape(GradientDrawable.RECTANGLE)
                        let leftBorderRadius = paramsObj.getNumber('leftBorderRadius')
                        if (leftBorderRadius != null) {
                            gradientDrawable.setCornerRadius(leftBorderRadius.toFloat())
                        }
                        let leftBorderWidth = paramsObj.getNumber('leftBorderWidth')
                        let leftBorderColor = paramsObj.getString('leftBorderColor')
                        let bgColor = paramsObj.getString('leftBgColor')
                        let padding = paramsObj.getNumber('padding')
                        if (leftBorderWidth != null && leftBorderColor != null) {
                            let bdc = Color.parseColor(leftBorderColor)
                            gradientDrawable.setStroke(leftBorderWidth.toInt(), bdc);
                        }
                        if (bgColor != null) {
                            gradientDrawable.setColor(Color.parseColor(bgColor));
                        }
                        ViewCompat.setBackground(leftTextView, gradientDrawable);
                        if (padding != null) {
                            leftTextView.setPadding(padding.toInt(), padding.toInt(), padding.toInt(), padding.toInt());
                        }
                    }

                    let space10 = new View(UTSAndroid.getUniActivity()!)
                    let params = new LinearLayout.LayoutParams(10, LinearLayout.LayoutParams.MATCH_PARENT) //单位 px
                    space10.setLayoutParams(params)
                    markerBit.addView(space10)

                    let rightTextView = new TextView(UTSAndroid.getUniActivity()!)
                    markerBit.addView(rightTextView)
                    rightTextView.setGravity(Gravity.CENTER_VERTICAL)
                    rightTextView.setText(rightTitle)
                    let rightFontColor = paramsObj.getString('rightFontColor')
                    if (rightFontColor != null) {
                        rightTextView.setTextColor(Color.parseColor(rightFontColor))
                    }
                    let rightFontSize = paramsObj.getNumber('rightFontSize')
                    if (rightFontSize != null) {
                        rightTextView.setTextSize(rightFontSize.toFloat())
                    }
                    rightTextView.setTextAlignment(View.TEXT_ALIGNMENT_TEXT_START)
                    
                    let gradientDrawable = new GradientDrawable()
                    gradientDrawable.setShape(GradientDrawable.RECTANGLE)
                    let borderRadius = paramsObj.getNumber('rightBorderRadius')
                    if (borderRadius != null) {
                        gradientDrawable.setCornerRadius(borderRadius.toFloat())
                    }
                    let bgColor = paramsObj.getString('rightBgColor')
                    let padding = paramsObj.getNumber('rightBgTextPadding')
                    if (bgColor != null) {
                        pluginLog(`设置右侧背景色${bgColor}`);
                        gradientDrawable.setColor(Color.parseColor(bgColor));
                    }
                    ViewCompat.setBackground(rightTextView, gradientDrawable);
                    if (padding != null) {
                        rightTextView.setPadding(padding.toInt(), padding.toInt(), padding.toInt(), padding.toInt());
                    }
					let needShadow = paramsObj.getBoolean('needShadow')
					if (needShadow != null && needShadow ==true){
						let shadow = 20
						pluginLog('设置右侧文字阴影');
						rightTextView.elevation = shadow.toFloat()
						rightTextView.translationZ = shadow.toFloat()
					}

                    let bitmapDescriptor = BitmapDescriptorFactory.fromView(markerBit)
                    markerOption.icon(bitmapDescriptor)

                    let density = UTSAndroid.getUniActivity()!.getResources().getDisplayMetrics().scaledDensity as number
                    let textSizePx = rightFontSize! * density
                    let paint = new Paint();
                    paint.setTextSize(textSizePx.toFloat());
                    paint.setTypeface(Typeface.DEFAULT); // 根据实际情况设置字体
                    let rightTextWidth = paint.measureText(rightTitle);
                    let markerWidth = leftHeight + 10 + rightTextWidth
                    let anchorX = leftHeight / 2.0 / markerWidth
                    let anchorY = 0.5

                    pluginLog(`自定义横向callout,markerWidth:${markerWidth},anchorX:${anchorX},anchorY:${anchorY}`)
                    markerOption.anchor(anchorX.toFloat(), anchorY.toFloat())

                    let marker = aMap.addMarker(markerOption)
                    let markerInCache = new Map<string, any>()
                    markerInCache.set('id', id)
                    markerInCache.set('marker', marker)
                    markerInCache.set('info', paramsObj)
                    this.markersCache.push(markerInCache)

                }
            },
            addMarkers(params : string) {
                let paramsObjArray = JSON.parseArray(params)
                if (paramsObjArray == null) {
                    pluginLog('错误，addMarkers方法需要参数')
                    return
                }
                pluginLog(`插件层添加marker:${params}`)
                for (let i = 0; i < paramsObjArray.length; i++) {
                    let paramsObj = paramsObjArray[i] as UTSJSONObject
                    if (paramsObj == null) {
                        pluginLog('错误，addMarker方法需要marker参数')
                        return
                    }
                    let title = paramsObj.getString('title')
                    let subtitle = paramsObj.getString('subtitle')
                    let lat = paramsObj.getNumber('lat')
                    let lng = paramsObj.getNumber('lng')
                    let id = paramsObj.getString('id')
                    let anchor = paramsObj.getString('anchor')
                    if (title == null) {
                        pluginLog('错误，addMarker方法需要title参数')
                        return
                    }
                    if (lat == null) {
                        pluginLog('错误，addMarker方法需要lat参数，数字类型')
                        return
                    }
                    if (lng == null) {
                        pluginLog('错误，addMarker方法需要lng参数，数字类型')
                        return
                    }
                    if (id == null) {
                        pluginLog('错误，addMarker方法需要id参数')
                        return
                    }
                    if (subtitle == null) {
                        subtitle = ''
                    }
                    if (anchor == null) {
                        anchor = 'center'
                    }

                    let latLng = new LatLng(lat.toDouble(), lng.toDouble())
                    let anchorX = 0.5
                    let anchorY = 0.5
                    let markerOption = new MarkerOptions().position(latLng).title(title).snippet(subtitle)
                    let aMap = this.$el!.getMap()
					
					
					let zIndex = paramsObj.getNumber('zIndex')
					if(zIndex != null){
						markerOption.zIndex(zIndex.toFloat())
					}
					let draggable = paramsObj.getBoolean('draggable')
					if(draggable == true){
						markerOption.draggable(true)
					}

                    let icon = paramsObj.getString('icon')
                    if (icon == null || icon.startsWith('http') == false) {
                        icon = 'https://a.amap.com/jsapi_demos/static/demo-center/icons/poi-marker-default.png'
                    }

                    let iconBase64 = paramsObj.getString('iconBase64')
                    let iconBase64Bitmap : Bitmap | null = null
                    if (iconBase64 != null) {
                        try {
                            iconBase64Bitmap = powuts.base64ToBitmap(iconBase64)
                        } catch (e) {
                            pluginLog(`addMarkers base64转bitmap失败:${e}`)
                        }
                    }
                    pluginLog(`转出来的base64是否为空:${iconBase64Bitmap == null}`)

                    runImageIo(() => {
                        pluginLog('读取本地缓存');
                        let bitmap : Bitmap | null = null
                        try {
                            if (iconBase64Bitmap != null) {
                                bitmap = iconBase64Bitmap
                            } else {
                                let file = new File(UTSAndroid.getUniActivity()!.getCacheDir(), icon.hashCode().toString())
                                if (file.exists()) {
                                    pluginLog('存在本地缓存图片')
                                    bitmap = BitmapFactory.decodeFile(file.getAbsolutePath())
                                } else {
                                    pluginLog('本地无缓存图片，从网络获取')
                                    let stream = new URL(icon).openStream()
                                    try {
                                        bitmap = BitmapFactory.decodeStream(stream)
                                    } finally {
                                        stream.close()
                                    }
                                    if (bitmap != null) {
                                        let fos = new FileOutputStream(file)
                                        try {
                                            bitmap.compress(Bitmap.CompressFormat.PNG, 100, fos)
                                        } finally {
                                            fos.close()
                                        }
                                    }
                                }
                            }
                        } catch (e) {
                            pluginLog(`addMarkers icon下载或解码失败:${e}`)
                        }
                        let iconWidth = paramsObj.getNumber('iconWidth')
                        let iconHeight = paramsObj.getNumber('iconHeight')
                        if (iconWidth != null && iconHeight != null && bitmap != null) {
                            pluginLog(`icon图片转成宽${iconWidth}px,高${iconHeight}px`)
                            try {
                                bitmap = Bitmap.createScaledBitmap(bitmap!, iconWidth.toInt(), iconHeight.toInt(), true)
                            } catch (e) {
                                pluginLog(`addMarkers icon缩放失败:${e}`)
                            }
                        }
                        // 处理圆角
                        let iconRadius = paramsObj.getNumber('iconRadius')
                        if (iconRadius != null && bitmap != null) {
                            pluginLog(`icon图片设置圆角${iconRadius}px`)
                            try {
                                bitmap = powuts.getRoundedCornerBitmap(bitmap!, iconRadius.toInt())
                            } catch (e) {
                                pluginLog(`addMarkers icon圆角处理失败:${e}`)
                            }
                        }
                        runInMain(() => {
                            if (paramsObj['callout'] == null) {
                                // 如果没有气泡，直接展示icon
                                if (bitmap != null) {
                                    let rotatedBitmap = bitmap
                                    let rotate = paramsObj.getNumber('rotate')
                                    if (rotate != null) {
                                        rotatedBitmap = rotateBitmap(bitmap!, rotate.toFloat())
                                    }
                                    let bitmapDescriptor = BitmapDescriptorFactory.fromBitmap(rotatedBitmap);
                                    markerOption.icon(bitmapDescriptor)
                                }
                                pluginLog('设置锚点', anchor);
                                if (anchor == 'bottomCenter') {
                                    let x = 0.5
                                    let y = 1
                                    markerOption.anchor(x.toFloat(), y.toFloat())
                                } else {
                                    let x = 0.5
                                    markerOption.anchor(x.toFloat(), x.toFloat())
                                }
                                let marker = aMap.addMarker(markerOption)
                                let markerInCache = this.createMarkerCacheEntry(id!, marker, paramsObj)
                                this.markersCache.push(markerInCache)
                            } else {
                                // 展示气泡
                                pluginLog('自定义callout,id:' + id)
                                let calloutObj = paramsObj['callout'] as UTSJSONObject
                                let calloutText = calloutObj.getString('content')
                                if (calloutText == null) {
                                    calloutText = paramsObj.getString('title')
                                }
                                if (calloutText == null || calloutText.length == 0) {
                                    pluginLog('自定义气泡缺少content字段, id:' + id)
                                }

                                // 统计需要加载的图片数量
                                let imagesToLoad = 0
                                let leftIcon = calloutObj.getJSON('leftIcon')
                                let rightIcon = calloutObj.getJSON('rightIcon')
                                if (leftIcon != null && leftIcon.getString('url') != null) {
                                    imagesToLoad++
                                }
                                if (rightIcon != null && rightIcon.getString('url') != null) {
                                    imagesToLoad++
                                }

                                // 创建水平布局容器，用于放置左图标、文字、右图标
                                let contentLayout = new LinearLayout(UTSAndroid.getUniActivity()!)
                                contentLayout.setOrientation(LinearLayout.HORIZONTAL)
                                contentLayout.setGravity(Gravity.CENTER_VERTICAL)

                                let leftImageView : ImageView | null = null
                                let rightImageView : ImageView | null = null
                                let textView : TextView | null = null
                                let loadedImages = 0

                                // 完成所有图片加载后的回调
                                let onAllImagesLoaded = () => {
                                    loadedImages++
                                    pluginLog(`callout图片加载进度: ${loadedImages}/${imagesToLoad}`)
                                    if (loadedImages >= imagesToLoad) {
                                        pluginLog('callout所有图片加载完成，开始生成marker')
                                        runInMain(() => {
                                            let markerBit = new LinearLayout(UTSAndroid.getUniActivity()!)
                                            markerBit.setOrientation(LinearLayout.VERTICAL)
                                            markerBit.addView(contentLayout)

                                            // 添加 marker icon
                                            if (bitmap != null) {
                                                let imageView = new ImageView(UTSAndroid.getUniActivity()!)
                                                let rotatedBitmap = bitmap
                                                let rotate = paramsObj.getNumber('rotate')
                                                if (rotate != null) {
                                                    rotatedBitmap = rotateBitmap(bitmap!, rotate.toFloat())
                                                }
                                                imageView.setImageBitmap(rotatedBitmap)
                                                let spave10 = new View(UTSAndroid.getUniActivity()!)
                                                let params = new LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, 10);
                                                spave10.setLayoutParams(params)
                                                markerBit.addView(spave10)
                                                markerBit.addView(imageView)
                                            }

                                            let bitmapDescriptor = BitmapDescriptorFactory.fromView(markerBit);
                                            markerOption.icon(bitmapDescriptor)
                                            // 如果存在气泡，强制设置anchor为底部中间
                                            anchor = 'bottomCenter'

                                            pluginLog('设置锚点', anchor);
                                            if (anchor == 'bottomCenter') {
                                                let x = 0.5
                                                let y = 1
                                                markerOption.anchor(x.toFloat(), y.toFloat())
                                            } else {
                                                let x = 0.5
                                                markerOption.anchor(x.toFloat(), x.toFloat())
                                            }
                                            let marker = aMap.addMarker(markerOption)
                                            let markerInCache = this.createMarkerCacheEntry(id!, marker, paramsObj, markerBit, textView!)
                                            this.markersCache.push(markerInCache)
                                        })
                                    }
                                }

                                // 处理左图标
                                if (leftIcon != null) {
                                    let leftIconUrl = leftIcon.getString('url')
                                    let leftIconWidth = leftIcon.getNumber('width')
                                    let leftIconHeight = leftIcon.getNumber('height')
                                    if (leftIconUrl != null && leftIconWidth != null && leftIconHeight != null) {
                                        leftImageView = new ImageView(UTSAndroid.getUniActivity()!)
                                        let leftIconParams = new LinearLayout.LayoutParams(leftIconWidth.toInt(), leftIconHeight.toInt())
                                        leftImageView!.setLayoutParams(leftIconParams)
                                        leftImageView!.setScaleType(ImageView.ScaleType.FIT_CENTER)
                                        contentLayout.addView(leftImageView!)

                                        // 使用公共方法异步加载左图标
                                        let leftIconForLoad = leftIconUrl.startsWith('http') ? leftIconUrl : null
                                        let leftIconBase64 = leftIconUrl.startsWith('http') ? null : leftIconUrl
                                        bitmapFromUrlOrBase64(leftIconForLoad, leftIconBase64, leftIconWidth, leftIconHeight, (leftBitmap) => {
                                            if (leftBitmap != null && leftImageView != null) {
                                                leftImageView!.setImageBitmap(leftBitmap)
                                            }
                                            onAllImagesLoaded()
                                        })

                                        // 添加左图标和文字之间的间距
                                        let leftSpace = new View(UTSAndroid.getUniActivity()!)
                                        let leftSpaceParams = new LinearLayout.LayoutParams(5, LinearLayout.LayoutParams.MATCH_PARENT)
                                        leftSpace.setLayoutParams(leftSpaceParams)
                                        contentLayout.addView(leftSpace)
                                    }
                                }

                                // 创建文字 TextView
                                textView = new TextView(UTSAndroid.getUniActivity()!)
                                textView!.setText(calloutText)
                                textView!.setGravity(Gravity.CENTER_VERTICAL)
                                let textColor = calloutObj.getString('textColor')
                                if (textColor != null) {
                                    textView!.setTextColor(Color.parseColor(textColor))
                                }
                                let fontSize = calloutObj.getNumber('fontSize')
                                if (fontSize != null) {
                                    textView!.setTextSize(fontSize.toFloat())
                                }
                                let textAlign = calloutObj.getString('textAlign')
                                if (textAlign != null) {
                                    textAlign = textAlign.toLowerCase()
                                    if (textAlign == 'left') {
                                        textView!.setTextAlignment(View.TEXT_ALIGNMENT_TEXT_START);
                                    } else if (textAlign == 'center') {
                                        textView!.setTextAlignment(View.TEXT_ALIGNMENT_CENTER);
                                    } else if (textAlign == 'right') {
                                        textView!.setTextAlignment(View.TEXT_ALIGNMENT_TEXT_END);
                                    }
                                }
                                contentLayout.addView(textView!)

                                // 设置背景和边框到整个 contentLayout
                                let gradientDrawable = new GradientDrawable()
                                gradientDrawable.setShape(GradientDrawable.RECTANGLE)
                                let borderRadius = calloutObj.getNumber('borderRadius')
                                if (borderRadius != null) {
                                    gradientDrawable.setCornerRadius(borderRadius.toFloat())
                                }
                                let borderWidth = calloutObj.getNumber('borderWidth')
                                let borderColor = calloutObj.getString('borderColor')
                                let bgColor = calloutObj.getString('bgColor')
                                let padding = calloutObj.getNumber('padding')
                                if (borderWidth != null && borderColor != null) {
                                    let bdc = Color.parseColor(borderColor)
                                    gradientDrawable.setStroke(borderWidth.toInt(), bdc);
                                }
                                if (bgColor != null) {
                                    gradientDrawable.setColor(Color.parseColor(bgColor));
                                }
                                ViewCompat.setBackground(contentLayout, gradientDrawable);
                                if (padding != null) {
                                    contentLayout.setPadding(padding.toInt(), padding.toInt(), padding.toInt(), padding.toInt());
                                }

                                // 处理右图标
                                if (rightIcon != null) {
                                    let rightIconUrl = rightIcon.getString('url')
                                    let rightIconWidth = rightIcon.getNumber('width')
                                    let rightIconHeight = rightIcon.getNumber('height')
                                    if (rightIconUrl != null && rightIconWidth != null && rightIconHeight != null) {
                                        // 添加文字和右图标之间的间距
                                        let rightSpace = new View(UTSAndroid.getUniActivity()!)
                                        let rightSpaceParams = new LinearLayout.LayoutParams(5, LinearLayout.LayoutParams.MATCH_PARENT)
                                        rightSpace.setLayoutParams(rightSpaceParams)
                                        contentLayout.addView(rightSpace)

                                        rightImageView = new ImageView(UTSAndroid.getUniActivity()!)
                                        let rightIconParams = new LinearLayout.LayoutParams(rightIconWidth.toInt(), rightIconHeight.toInt())
                                        rightImageView!.setLayoutParams(rightIconParams)
                                        rightImageView!.setScaleType(ImageView.ScaleType.FIT_CENTER)
                                        contentLayout.addView(rightImageView!)

                                        // 使用公共方法异步加载右图标
                                        let rightIconForLoad = rightIconUrl.startsWith('http') ? rightIconUrl : null
                                        let rightIconBase64 = rightIconUrl.startsWith('http') ? null : rightIconUrl
                                        bitmapFromUrlOrBase64(rightIconForLoad, rightIconBase64, rightIconWidth, rightIconHeight, (rightBitmap) => {
                                            if (rightBitmap != null && rightImageView != null) {
                                                rightImageView!.setImageBitmap(rightBitmap)
                                            }
                                            onAllImagesLoaded()
                                        })
                                    }
                                }

                                // 如果没有需要加载的图片，直接生成marker
                                if (imagesToLoad == 0) {
                                    pluginLog('callout没有图片需要加载，直接生成marker')
                                    let markerBit = new LinearLayout(UTSAndroid.getUniActivity()!)
                                    markerBit.setOrientation(LinearLayout.VERTICAL)
                                    markerBit.addView(contentLayout)

                                    // 添加 marker icon
                                    if (bitmap != null) {
                                        let imageView = new ImageView(UTSAndroid.getUniActivity()!)
                                        let rotatedBitmap = bitmap
                                        let rotate = paramsObj.getNumber('rotate')
                                        if (rotate != null) {
                                            rotatedBitmap = rotateBitmap(bitmap!, rotate.toFloat())
                                        }
                                        imageView.setImageBitmap(rotatedBitmap)
                                        let spave10 = new View(UTSAndroid.getUniActivity()!)
                                        let params = new LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, 10);
                                        spave10.setLayoutParams(params)
                                        markerBit.addView(spave10)
                                        markerBit.addView(imageView)
                                    }

                                    let bitmapDescriptor = BitmapDescriptorFactory.fromView(markerBit);
                                    markerOption.icon(bitmapDescriptor)
                                    // 如果存在气泡，强制设置anchor为底部中间
                                    anchor = 'bottomCenter'

                                    pluginLog('设置锚点', anchor);
                                    if (anchor == 'bottomCenter') {
                                        let x = 0.5
                                        let y = 1
                                        markerOption.anchor(x.toFloat(), y.toFloat())
                                    } else {
                                        let x = 0.5
                                        markerOption.anchor(x.toFloat(), x.toFloat())
                                    }
                                    let marker = aMap.addMarker(markerOption)
                                    let markerInCache = this.createMarkerCacheEntry(id!, marker, paramsObj, markerBit, textView!)
                                    this.markersCache.push(markerInCache)
                                }
                            }
                        })
                    })

                }
            },
            zoomTo(params : string) {
                let paramsObj = JSON.parseObject(params)
                if (paramsObj == null) {
                    pluginLog('错误，zoomTo方法需要zoomLevel参数')
                    return
                }
                let zoomLevel = paramsObj.getNumber('zoomLevel')
                if (zoomLevel == null) {
                    pluginLog('错误，zoomTo方法需要zoomLevel参数')
                    return
                }
                pluginLog(`插件层缩放地图到${zoomLevel}级`);
                runInMain(() => {
                    let cameraUpdate = CameraUpdateFactory.zoomTo(zoomLevel.toFloat())
                    let aMap = this.$el!.getMap()
                    aMap.moveCamera(cameraUpdate)
                })

            },
            moveTo(params : string) {
                let point = JSON.parseObject(params)
                if (point == null) {
                    pluginLog('错误，moveTo方法需要参数')
                    return
                }
                let lat = point.getNumber('lat')
                let lng = point.getNumber('lng')
                let animate = point.getBoolean('animate')
                if (lng == null) {
                    pluginLog('错误，moveTo方法需要lng参数')
                    return
                }
                if (lat == null) {
                    pluginLog('错误，moveTo方法需要lat参数')
                    return
                }
                pluginLog(`插件层移动地图到: ${JSON.stringify(point)}`)
                let latlng = new LatLng(lat.toDouble(), lng.toDouble())
                runInMain(() => {
                    let update = CameraUpdateFactory.newLatLng(latlng)
                    let aMap = this.$el!.getMap()
                    if (animate == null || animate == false) {
                        aMap.moveCamera(update)
                    } else {
                        aMap.animateCamera(update)
                    }
                })


            },
            getCameraInfo() : UTSJSONObject {
                let aMap = this.$el!.getMap()
                let cameraPosition = aMap.getCameraPosition();
                let targetLatLng = cameraPosition.target;
                let res = {
                    'lon': targetLatLng.longitude,
                    'lat': targetLatLng.latitude,
                    'zoom': cameraPosition.zoom,
                    'rotation': cameraPosition.bearing,
                }
                pluginLog(`插件层获取地图当前视角信息:${JSON.stringify(res)}`);
                return res
            },
            enableRotateGesture(enable : boolean) {
                pluginLog(`设置是否开启旋转手势：${enable}`)
                runInMain(() => {
                    let aMap = this.$el!.getMap()
                    let uiSettings = aMap.getUiSettings()
                    uiSettings.setRotateGesturesEnabled(enable)
                })
            },
            enableTiltGesture(enable : boolean) {
                pluginLog(`设置是否开启倾斜手势：${enable}`)
                runInMain(() => {
                    let aMap = this.$el!.getMap()
                    let uiSettings = aMap.getUiSettings()
                    uiSettings.setTiltGesturesEnabled(enable)
                })

            },
            enableScrollGesture(enable : boolean) {
                pluginLog(`设置是否开启拖拽手势：${enable}`)
                runInMain(() => {
                    let aMap = this.$el!.getMap()
                    let uiSettings = aMap.getUiSettings()
                    uiSettings.setScrollGesturesEnabled(enable)
                })

            },
            enableZoomGesture(enable : boolean) {
                pluginLog(`设置是否开启缩放手势：${enable}`)
                runInMain(() => {
                    let aMap = this.$el!.getMap()
                    let uiSettings = aMap.getUiSettings()
                    uiSettings.setZoomGesturesEnabled(enable)
                })
            },
            showZoomBtn(show : boolean) {
                pluginLog(`设置是否展示缩放按钮：${show}`)
                runInMain(() => {
                    let aMap = this.$el!.getMap()
                    let uiSettings = aMap.getUiSettings()
                    uiSettings.setZoomControlsEnabled(show)
                })
            },
            showCompassBtn(show : boolean) {
                pluginLog(`设置是否展示指南针按钮：${show}`)
                runInMain(() => {
                    let aMap = this.$el!.getMap()
                    let uiSettings = aMap.getUiSettings()
                    uiSettings.setCompassEnabled(show)
                })
            },
            showMyLocationBtn(show : boolean) {
                pluginLog(`设置是否展示定位按钮：${show}`)
                runInMain(() => {
                    let aMap = this.$el!.getMap()
                    let uiSettings = aMap.getUiSettings()
                    uiSettings.setMyLocationButtonEnabled(show)
                })
            },
            showMyLocation(params : string) {
                pluginLog(`设置是否展示自身位置：${params}`)
                let params = JSON.parseObject(params)
                if (params == null) {
                    pluginLog('错误，showMyLocation方法需要参数')
                    return
                }
                let show = params.getBoolean('show')
                if (show == null) {
                    pluginLog('错误，showMyLocation方法需要参数show')
                    return
                }
                let updatingMapCenter = params.getBoolean('updatingMapCenter')
                runInMain(() => {
                    let aMap = this.$el!.getMap()
                    if (show) {
                        let myLocationStyle = new MyLocationStyle()
                        myLocationStyle.interval(2000) //设置连续定位模式下的定位间隔，只在连续定位模式下生效，单次定位模式下不会生效。单位为毫秒。
                        if (updatingMapCenter == true) {
                            myLocationStyle.myLocationType(MyLocationStyle.LOCATION_TYPE_LOCATION_ROTATE)
                        } else {
                            myLocationStyle.myLocationType(MyLocationStyle.LOCATION_TYPE_LOCATION_ROTATE_NO_CENTER)
                        }
                        aMap.setMyLocationStyle(myLocationStyle)//设置定位蓝点的Style
                        aMap.setMyLocationEnabled(true)// 设置为true表示启动显示定位蓝点，false表示隐藏定位蓝点并不进行定位，默认是false。
                    } else {
                        aMap.setMyLocationEnabled(false)
                    }

                })
            },
            showTraffic(show : boolean) {
                pluginLog(`设置是否展示路况信息：${show}`)
                runInMain(() => {
                    let aMap = this.$el!.getMap()
                    aMap.setTrafficEnabled(show)
                })
            },
            // 控制底图文字标注（含 POI 名称等），对应 AMap.showMapText
            showMapPoi(show : boolean) {
                pluginLog(`设置是否展示地图POI标注：${show}`)
                runInMain(() => {
                    let aMap = this.$el!.getMap()
                    aMap.showMapText(show)
                })
            },

        },
        /**
         * [可选实现] 组件被创建，组件第一个生命周期，
         * 在内存中被占用的时候被调用，开发者可以在这里执行一些需要提前执行的初始化逻辑
         */
        created() {

        },
        /**
         * [可选实现] 对应平台的view载体即将被创建，对应前端beforeMount
         */
        NVBeforeLoad() {

        },
        /**
         * [必须实现] 创建原生View，必须定义返回值类型
         * 开发者需要重点实现这个函数，声明原生组件被创建出来的过程，以及最终生成的原生组件类型
         * （Android需要明确知道View类型，需特殊校验）
         */
        NVLoad() : MapView {
            let mapView = new MapView($androidContext!)
            mapView.onCreate(null)
            let aMap = mapView.getMap()
            this.tiandituController = new PowTiandituController($androidContext!, aMap)
            this.updateTiandituOverlay()
            this.moveAnimationController = new PowAmapAllMoveAnimationController(aMap)
            this.markerClickListener = new PowMarkerClickListener(this, this.markersCache)
            aMap.setOnMarkerClickListener(this.markerClickListener!)
            this.markerClickListener!.markersCache = this.markersCache

            this.massPointClickListener = new PowMassPointClickListener(this)
            aMap.setOnMultiPointClickListener(this.massPointClickListener!)

            this.markerDragListener = new PowMarkerDragListener(this, this.markersCache)
            aMap.setOnMarkerDragListener(this.markerDragListener!)
            this.markerDragListener!.markersCache = this.markersCache
            
            this.cameraListener = new PowCameraChangeListener(this, aMap)
            aMap.addOnCameraChangeListener(this.cameraListener)
            this.mapLoadedListener = new PowMapLoadedListener(this)
            aMap.setOnMapLoadedListener(this.mapLoadedListener!)
            this.amapClickListener = new PowAmapClickListener(this, this.circlesCache, this.polygonsCache)
            aMap.setOnMapClickListener(this.amapClickListener)
            screenshotListener = new PowOnMapScreenShotListener(this)
            mapView.onResume()
            this.didResumeMapView = true
            this.didShowMapView = true
            return mapView
	        },
	        NVLoaded() {
	            this.applyInitLocation(this.initlocation)
	        },
        NVLayouted() {

        },
        NVBeforeUnload() {
            pluginLog('地图即将释放')
            if (this.$el != null && this.didResumeMapView) {
                this.$el!.onPause()
                this.didResumeMapView = false
            }
            this.didShowMapView = false
            this.removeAllMarkers()
            this.removeAllMassPoints()
            this.removeAllPolylines()
            this.removeAllCircles()
            this.removeAllPolygons()
            if (this.$el != null && this.markerClickListener != null) {
                this.$el!.getMap().removeOnMarkerClickListener(this.markerClickListener)
            }
            this.markerClickListener?.releaseComponent()
            this.markerClickListener = null

            this.massPointClickListener?.releaseComponent()
            this.massPointClickListener = null
            
            if (this.$el != null && this.markerDragListener != null) {
                this.$el!.getMap().removeOnMarkerDragListener(this.markerDragListener)
            }
            this.markerDragListener?.releaseComponent()
            this.markerDragListener = null
            
            this.cameraListener?.releaseComponent()
            this.cameraListener = null
            this.mapLoadedListener?.releaseComponent()
            this.mapLoadedListener = null
            this.amapClickListener?.releaseComponent()
            this.amapClickListener = null
            this.tiandituController?.clear()
            this.tiandituController = null
            this.moveAnimationController?.removeAll()
            this.moveAnimationController = null
            screenshotListener?.releaseComponent()
            screenshotListener = null
            this.$el!.onDestroy()

        },
        NVUnloaded() {
            pluginLog(`amapall 已销毁`);
        },
        unmounted() {

        },
        NVMeasure(size : UTSSize) : UTSSize {
            return size;
        }
    }
    let screenshotListener : PowOnMapScreenShotListener | null = null
    class PowOnMapScreenShotListener extends AMap.OnMapScreenShotListener {
        private comp : UTSComponent<MapView> | null;
        constructor(comp : UTSComponent<MapView>) {
            super();
            this.comp = comp;
        }
        releaseComponent() {
            this.comp = null
        }
        override onMapScreenShot(bitmap : Bitmap) { }
        override onMapScreenShot(bitmap : Bitmap, status : Int) {
            if (null == bitmap) {
                pluginLog('截图回调是null');
                return;
            }
            let fileName = `powuts_${new Date().valueOf()}.png`;
            let filePath = `${UTSAndroid.getUniActivity()!.getCacheDir().getAbsolutePath()}/${fileName}`;
            let file = new File(filePath);
            let fos = new FileOutputStream(file);
            let write2fileRes = bitmap.compress(Bitmap.CompressFormat.PNG, 100, fos);
            pluginLog(`截图写文件成功${write2fileRes}`);
            fos.flush();
            fos.close();
            let res = {
                'path': filePath,
                'hasGrid': status == 0,
                'timestamp': new Date().valueOf()
            }
            this.comp?.$emit("mapScreenshotRes", JSON.stringify(res))
        }
    }
    class PowMarkerDragListener extends AMap.OnMarkerDragListener {
        private comp : UTSComponent<MapView> | null
        public markersCache : Array<Map<string, any>> | null
        constructor(comp : UTSComponent<MapView>, markersCache : Array<Map<string, any>> | null) {
            super();
            this.comp = comp;
            this.markersCache = markersCache
        }
        releaseComponent() {
            this.comp = null
            this.markersCache = null
        }
		onMarkerDragCallback(marker:Marker , state: string){
			if (this.markersCache == null) {
			    return 
			}
			for (let index = 0; index < this.markersCache!.length; index++) {
			    let markerInCache = this.markersCache![index]
			    let markerOfAndroidObj = markerInCache['marker'] as Marker
			    let markerIdInCache = markerInCache['id'] as string
			    let markerInfo = markerInCache['info'] as UTSJSONObject
			    if (markerOfAndroidObj == marker) {
			        pluginLog('在缓存中找到了被拖动的marker,id:' + markerIdInCache)
					let latLng = marker.getPosition()
					let lat = latLng.latitude
					let lon = latLng.longitude

					let detail = {
						id: markerIdInCache,
						dragState: state,
						lat,
						lon
					}
			        this.comp?.$emit("markerDrag", JSON.stringify(detail))
			        break
			    }
			}
		}
        override onMarkerDragStart(marker : Marker) {
			this.onMarkerDragCallback(marker, 'start')
        }
        override onMarkerDrag(marker : Marker) {
			this.onMarkerDragCallback(marker, 'dragging')
        }
        override onMarkerDragEnd(marker : Marker) {
			this.onMarkerDragCallback(marker, 'end')
        }
    }
    class PowMarkerClickListener extends AMap.OnMarkerClickListener {
        private comp : UTSComponent<MapView> | null
        public markersCache : Array<Map<string, any>> | null
        constructor(comp : UTSComponent<MapView>, markersCache : Array<Map<string, any>> | null) {
            super();
            this.comp = comp;
            this.markersCache = markersCache
        }
        releaseComponent() {
            this.comp = null
            this.markersCache = null
        }
        override onMarkerClick(marker : Marker) : boolean {
            if (this.markersCache == null) {
                return false
            }
            for (let index = 0; index < this.markersCache!.length; index++) {
                let markerInCache = this.markersCache![index]
                let markerOfAndroidObj = markerInCache['marker'] as Marker
                let markerIdInCache = markerInCache['id'] as string
                let markerInfo = markerInCache['info'] as UTSJSONObject
                if (markerOfAndroidObj == marker) {
                    pluginLog('在缓存中找到了被点击的marker,id:' + markerIdInCache)
                    this.comp?.$emit("markerClick", JSON.stringify(markerInfo))
                    break
                }
            }
            return true
        }
    }
    class PowMassPointClickListener extends AMap.OnMultiPointClickListener {
        private comp : UTSComponent<MapView> | null
        constructor(comp : UTSComponent<MapView>) {
            super()
            this.comp = comp
        }
        releaseComponent() {
            this.comp = null
        }
        override onPointClick(item : MultiPointItem) : boolean {
            let latLng = item.getLatLng()
            let detail = {
                id: item.getCustomerId(),
                title: item.getTitle(),
                lat: latLng.latitude,
                lng: latLng.longitude
            }
            this.comp?.$emit("massPointClick", JSON.stringify(detail))
            return true
        }
    }
    class PowAmapClickListener extends AMap.OnMapClickListener {
        private comp : UTSComponent<MapView> | null
        private circlesCache : Array<Map<string, any>> | null
        private polygonsCache : Array<Map<string, any>> | null
        constructor(comp : UTSComponent<MapView>, circlesCache : Array<Map<string, any>> | null, polygonsCache : Array<Map<string, any>> | null) {
            super();
            this.comp = comp
            this.circlesCache = circlesCache
            this.polygonsCache = polygonsCache
        }
        releaseComponent() {
            this.comp = null
            this.circlesCache = null
            this.polygonsCache = null
        }
        private distanceMeters(a : LatLng, b : LatLng) : number {
            let earthRadius = 6371000.0
            let dLat = (b.latitude - a.latitude) * Math.PI / 180.0
            let dLng = (b.longitude - a.longitude) * Math.PI / 180.0
            let lat1 = a.latitude * Math.PI / 180.0
            let lat2 = b.latitude * Math.PI / 180.0
            let v = Math.sin(dLat / 2.0) * Math.sin(dLat / 2.0) + Math.cos(lat1) * Math.cos(lat2) * Math.sin(dLng / 2.0) * Math.sin(dLng / 2.0)
            return earthRadius * 2.0 * Math.atan2(Math.sqrt(v), Math.sqrt(1.0 - v))
        }
        private pointInPolygon(point : LatLng, polygonPoints : Array<string>) : boolean {
            let inside = false
            let j = polygonPoints.length - 1
            for (let i = 0; i < polygonPoints.length; i++) {
                let pi = polygonPoints[i].split(',')
                let pj = polygonPoints[j].split(',')
                let piLng = parseFloat(pi[0]).toDouble()
                let piLat = parseFloat(pi[1]).toDouble()
                let pjLng = parseFloat(pj[0]).toDouble()
                let pjLat = parseFloat(pj[1]).toDouble()
                let intersects = ((piLat > point.latitude) != (pjLat > point.latitude)) &&
                    (point.longitude < (pjLng - piLng) * (point.latitude - piLat) / (pjLat - piLat) + piLng)
                if (intersects) {
                    inside = !inside
                }
                j = i
            }
            return inside
        }
        private emitOverlayClick(type : string, overlayInCache : Map<string, any>, latLng : LatLng) {
            let detail = new Map<string, any>()
            detail['type'] = type
            detail['id'] = overlayInCache.get('id') as string
            detail['lat'] = latLng.latitude
            detail['lng'] = latLng.longitude
            detail['info'] = overlayInCache.get('info') as UTSJSONObject
            this.comp?.$emit("overlayClick", JSON.stringify(detail))
        }
        override onMapClick(latLng : LatLng) {
            if (this.circlesCache != null) {
                for (let index = this.circlesCache!.length - 1; index >= 0; index--) {
                    let circleInCache = this.circlesCache![index]
                    let circle = circleInCache.get('circle') as Circle
                    if (this.distanceMeters(latLng, circle.getCenter()) <= circle.getRadius()) {
                        this.emitOverlayClick('circle', circleInCache, latLng)
                        return
                    }
                }
            }
            if (this.polygonsCache != null) {
                for (let index = this.polygonsCache!.length - 1; index >= 0; index--) {
                    let polygonInCache = this.polygonsCache![index]
                    let polygonInfo = polygonInCache.get('info') as UTSJSONObject
                    let points = polygonInfo.getArray('points') as Array<string>
                    if (points != null && this.pointInPolygon(latLng, points)) {
                        this.emitOverlayClick('polygon', polygonInCache, latLng)
                        return
                    }
                }
            }
            let res = {
                'lng': latLng.longitude,
                'lat': latLng.latitude,
            }
            this.comp?.$emit("mapClick", JSON.stringify(res))
        }
    }

    class PowMapLoadedListener extends AMap.OnMapLoadedListener {
        private comp : UTSComponent<MapView> | null
        constructor(comp : UTSComponent<MapView>) {
            super();
            this.comp = comp;
        }
        releaseComponent() {
            this.comp = null
        }
        override onMapLoaded() {
            let res = {
                'loaded': true
            }
            this.comp?.$emit("mapLoaded", JSON.stringify(res))
        }
    }

    class PowCameraChangeListener extends AMap.OnCameraChangeListener {
        private comp : UTSComponent<MapView> | null
        private aMap : AMap | null
		private isCameraChanging : boolean = false
        constructor(comp : UTSComponent<MapView>, aMap : AMap) {
            super();
            this.comp = comp;
            this.aMap = aMap;
        }
        releaseComponent() {
            this.comp = null
            this.aMap = null
        }
        private cameraChangeDetail(cameraPosition : CameraPosition) : UTSJSONObject {
            let targetLatLng = cameraPosition.target;
            let res = new UTSJSONObject()
            res.set('centerLon', targetLatLng.longitude)
            res.set('centerLat', targetLatLng.latitude)
            res.set('zoom', cameraPosition.zoom)
            res.set('rotation', cameraPosition.bearing)
            if (this.aMap != null) {
                let visibleRegion : VisibleRegion = this.aMap!.getProjection().getVisibleRegion()
                let leftTop = visibleRegion.farLeft
                let rightBottom = visibleRegion.nearRight
                res.set('leftTopLat', leftTop.latitude)
                res.set('leftTopLng', leftTop.longitude)
                res.set('rightBottomLat', rightBottom.latitude)
                res.set('rightBottomLng', rightBottom.longitude)
            }
            return res
        }
        override onCameraChange(cameraPosition : CameraPosition) {
            let res = this.cameraChangeDetail(cameraPosition)
            this.comp?.$emit("regionWillChange", JSON.stringify(res))
        }
        override onCameraChangeFinish(cameraPosition : CameraPosition) {
            let res = this.cameraChangeDetail(cameraPosition)
            this.comp?.$emit("regionDidChange", JSON.stringify(res))
        }
    }

    // let infoWindowCalloutListener = new PowMarkerCalloutListener()
    // class PowMarkerCalloutListener implements AMap.InfoWindowAdapter {
    // 	override getInfoWindow(marker : Marker) : View | null {
    // 		pluginLog('添加气泡的marker:', marker)
    // 		let calloutView = new LinearLayout(UTSAndroid.getUniActivity()!);
    // 		for (let index = 0; index < markersCache.length; index++) {
    // 			let markerInCache = markersCache[index]
    // 			let markerOfAndroidObj = markerInCache['marker'] as Marker
    // 			let markerIdInCache = markerInCache['id'] as string
    // 			let markerInfo = markerInCache['info'] as UTSJSONObject
    // 			if (markerOfAndroidObj == marker) {
    // 				let textView = new TextView(UTSAndroid.getUniActivity()!)
    // 				calloutView.addView(textView)
    // 				if (markerInfo['callout'] == null) {
    // 					let text = markerInfo.getString('title')
    // 					if (text == null) {
    // 						text = ''
    // 					}
    // 					let subtitle = markerInfo.getString('subtitle')
    // 					if (subtitle != null) {
    // 						text = text + '\n' + subtitle
    // 					}
    // 					textView.setText(text)
    // 					return calloutView
    // 				}
    // 				pluginLog('自定义callout,id:' + markerIdInCache)
    // 				let calloutObj = markerInfo['callout'] as UTSJSONObject
    // 				let calloutText = calloutObj.getString('content')
    // 				if (calloutText == null) {
    // 					calloutText = markerInfo.getString('title')
    // 				}
    // 				textView.setText(calloutText)
    // 				let textColor = calloutObj.getString('textColor')
    // 				if (textColor != null) {
    // 					textView.setTextColor(Color.parseColor(textColor))
    // 				}
    // 				let fontSize = calloutObj.getNumber('fontSize')
    // 				if (fontSize != null) {
    // 					textView.setTextSize(fontSize.toFloat())
    // 				}
    // 				let textAlign = calloutObj.getString('textAlign')
    // 				if (textAlign != null) {
    // 					textAlign = textAlign.toLowerCase()
    // 					if (textAlign == 'left') {
    // 						textView.setTextAlignment(View.TEXT_ALIGNMENT_TEXT_START);
    // 					} else if (textAlign == 'center') {
    // 						textView.setTextAlignment(View.TEXT_ALIGNMENT_CENTER);
    // 					} else if (textAlign == 'right') {
    // 						textView.setTextAlignment(View.TEXT_ALIGNMENT_TEXT_END);
    // 					}
    // 				}
    // 				let gradientDrawable = new GradientDrawable()
    // 				gradientDrawable.setShape(GradientDrawable.RECTANGLE)
    // 				let borderRadius = calloutObj.getNumber('borderRadius')
    // 				if (borderRadius != null) {
    // 					gradientDrawable.setCornerRadius(borderRadius.toFloat())
    // 				}
    // 				let borderWidth = calloutObj.getNumber('borderWidth')
    // 				let borderColor = calloutObj.getString('borderColor')
    // 				let bgColor = calloutObj.getString('bgColor')
    // 				let padding = calloutObj.getNumber('padding')
    // 				if (borderWidth != null && borderColor != null) {
    // 					let bdc = Color.parseColor(borderColor)
    // 					gradientDrawable.setStroke(borderWidth.toInt(), bdc);
    // 				}
    // 				if (bgColor != null) {
    // 					gradientDrawable.setColor(Color.parseColor(bgColor));
    // 				}
    // 				ViewCompat.setBackground(calloutView, gradientDrawable);
    // 				if (padding != null) {
    // 					calloutView.setPadding(padding.toInt(), padding.toInt(), padding.toInt(), padding.toInt());
    // 				}
    // 			}
    // 		}
    // 		return calloutView
    // 	}
    // 	override getInfoContents(marker : Marker) : View | null {
    // 		return null
    // 	}

    // }
</script>

<style>

</style>
