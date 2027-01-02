/**
 * loader.js —— JSBridge JS 门面（方案 A 契约，JSD-002）
 *
 * 契约真源：《电信APP能力接入方案-对外v3.md》§二/§四/§5.1（v2 基准内容 v3 未改动）+ 《…-对外v1.md》扩展方法
 *           + v3 §4.5/§4.6 两项新增 + 《高德用车JsBrdige技术文档》
 * 机制要点：
 *  1. 本文件**只定义** window.loadJSBridge；window.JSBridge / window.JSBridgeKeys
 *     由页面侧调用 window.loadJSBridge(main) 完成挂载（与高德打车页面接入机制一致）；
 *  2. 原生侧每个窗口、每次页面加载注入本文件（含跳域名后的新文档）；
 *  3. 回调登记表 window.__jsbCallbacks[id]，原生通过 __jsbCallbacks[id](resultJson) 回传**发起窗口**；
 *  4. **回调必达**：成功 / 失败 / 取消 / 超时都回调，且只回调一次，禁止静默；
 *  5. 统一错误键 errorMessage；code：0 成功 / -1 通用失败（含超时、未实现）/ -2 用户取消 / -3 参数错误；
 *  6. 未实现的方法不得出现在 JSBridgeKeys；被调用时回调 { code: -1, errorMessage: 'method not implemented' }。
 */
;(function (window) {
  'use strict';

  var NATIVE_OBJECT = '__amapNative';
  var CALLBACK_REGISTRY = '__jsbCallbacks';
  var CALLBACK_PREFIX = '__jsb_cb_';
  var COORD_TYPE = 'gcj02';
  var seq = 0;

  /** 已实现方法（14 项 = v2 四项 + v1 八项扩展 + v3 两项，JSD-005），与原生 @JavascriptInterface 一一对应。 */
  var SUPPORTED = {
    makePhoneCall: true,
    getCurrentLocation: true,
    pushWindow: true,
    popWindow: true,
    setClipboard: true,
    hideKeyboard: true,
    openMapNavigation: true,
    getSystemInfo: true,
    getAppName: true,
    setTitle: true,
    openShare: true,
    getAuthData: true,

    // ---- v3 两项（JSD-005；我方扩展方法，高德无同名能力）----
    getSystemBarHeight: true,
    setSystemBarStyle: true
  };

  /**
   * 超时兜底（毫秒）。
   * - getCurrentLocation：原生侧 3.5s 返回 error="1"，JS 兜底 4.5s（超出契约 4s 窗口后仍必达）；
   *   兜底载荷沿用定位契约形态 { error, longitude, latitude, city, coordType, code, errorMessage }。
   * - 其他方法：统一 { code, errorMessage } 形态，超时按通用失败 code = -1。
   */
  var TIMEOUTS = {
    getCurrentLocation: { ms: 4500, shape: 'location' },
    default: { ms: 8000, shape: 'code' }
  };

  function nextCallbackId() {
    seq += 1;
    return CALLBACK_PREFIX + new Date().getTime().toString(36) + '_' + seq;
  }

  function getRegistry() {
    if (!window[CALLBACK_REGISTRY]) {
      window[CALLBACK_REGISTRY] = {};
    }
    return window[CALLBACK_REGISTRY];
  }

  /** 调用原生：登记回调 → 调 __amapNative[method](id, paramsJson)。 */
  function invokeNative(method, params, cb) {
    var native = window[NATIVE_OBJECT];
    if (!native || typeof native[method] !== 'function') {
      if (typeof cb === 'function') {
        cb({ code: -1, errorMessage: 'native bridge unavailable: ' + method });
      }
      return;
    }

    var id = nextCallbackId();
    var store = getRegistry();
    var settled = false;
    var timer = null;

    function settle(result) {
      if (settled) {
        return; // 回调必达且只达一次
      }
      settled = true;
      if (timer) {
        clearTimeout(timer);
        timer = null;
      }
      try {
        delete store[id];
      } catch (e) {
        /* ignore */
      }
      if (typeof cb === 'function') {
        try {
          cb(result);
        } catch (e) {
          /* 页面回调异常不影响桥链路 */
        }
      }
    }

    store[id] = settle;

    var timeout = TIMEOUTS[method] || TIMEOUTS.default;
    timer = setTimeout(function () {
      if (timeout.shape === 'location') {
        // 定位契约：失败必须是 error = "1"，经纬度为空
        settle({ error: '1', longitude: null, latitude: null, city: '', coordType: COORD_TYPE,
                 code: -1, errorMessage: 'jsbridge timeout: ' + method });
      } else {
        settle({ code: -1, errorMessage: 'jsbridge timeout: ' + method });
      }
    }, timeout.ms);

    try {
      native[method](id, JSON.stringify(params == null ? {} : params));
    } catch (e) {
      settle({ code: -1, errorMessage: 'invoke failed: ' + ((e && e.message) || e) });
    }
  }

  /** 兼容 call(method, params, cb) 与 call(method, cb) 两种形态。 */
  function normalize(params, cb) {
    if (typeof params === 'function') {
      return { params: {}, cb: params };
    }
    return { params: params == null ? {} : params, cb: typeof cb === 'function' ? cb : null };
  }

  /** 统一入口：window.JSBridge.call(method, params, cb)。 */
  function call(method, params, cb) {
    var normalized = normalize(params, cb);
    if (typeof method !== 'string' || !SUPPORTED[method]) {
      // 契约 §4.5-4：未实现方法必须回调明确错误，禁止静默
      if (normalized.cb) {
        normalized.cb({ code: -1, errorMessage: 'method not implemented' });
      }
      return;
    }
    invokeNative(method, normalized.params, normalized.cb);
  }

  /** 具名包装：统一走 call，保持三参形态。 */
  function named(method, paramAdapter) {
    return function (params, cb) {
      var n = normalize(params, cb);
      call(method, paramAdapter ? paramAdapter(n.params) : n.params, n.cb);
    };
  }

  /**
   * 页面侧调用入口：挂载 window.JSBridge / window.JSBridgeKeys 后执行 main。
   * 重复注入场景下保持幂等（不重复挂载）。
   */
  function loadJSBridge(main) {
    if (!window.JSBridge || !window.JSBridgeKeys) {
      var JSBridge = {
        call: call,

        // ---- v2 四项 ----
        makePhoneCall: named('makePhoneCall', function (p) {
          return typeof p === 'string' ? { number: p } : p;
        }),
        getCurrentLocation: named('getCurrentLocation'),
        pushWindow: named('pushWindow'),
        popWindow: named('popWindow'),

        // ---- v1 八项扩展 ----
        setClipboard: named('setClipboard'),
        hideKeyboard: named('hideKeyboard'),
        openMapNavigation: named('openMapNavigation'),
        getSystemInfo: named('getSystemInfo'),
        getAppName: named('getAppName'),
        setTitle: named('setTitle'),
        openShare: named('openShare'),
        getAuthData: named('getAuthData'),

        // ---- v3 两项 ----
        getSystemBarHeight: named('getSystemBarHeight'),
        setSystemBarStyle: named('setSystemBarStyle')
      };

      window.JSBridge = JSBridge;
      // 能力探测：已实现方法名数组，未实现方法不得出现
      window.JSBridgeKeys = Object.keys(SUPPORTED);
    }

    if (typeof main === 'function') {
      try {
        main();
      } catch (e) {
        /* ignore */
      }
    }
  }

  // loader.js 只负责定义挂载入口，不在末尾补调
  if (!window.loadJSBridge) {
    window.loadJSBridge = loadJSBridge;
  }
})(window);
