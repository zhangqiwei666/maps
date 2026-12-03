// Android Key 须绑定实际打包使用的包名和签名 SHA1。
export const amapKeys = {
  android: '2a03c474e98264d59d1c7b78a06e8701',
  ios: '',
  web: import.meta.env.VITE_AMAP_WEB_KEY || '',
  webSecurityJsCode: import.meta.env.VITE_AMAP_WEB_SECURITY_CODE || ''
}
