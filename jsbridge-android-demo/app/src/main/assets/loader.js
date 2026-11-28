/**
 * loader.js —— JSBridge JS 门面（方案 A 契约）
 *
 * 契约真源：《电信APP能力接入方案-对外.md》§二/§四/§4.8 + 《高德用车JsBrdige技术文档》
 * 机制要点：
 *  1. 本文件**只定义** window.loadJSBridge；window.JSBridge / window.JSBridgeKeys
 *     由页面侧调用 window.loadJSBridge(main) 完成挂载（与高德打车页面接入机制一致）；
 *  2. 原生侧每次页面加载注入本文件（含跳高德域名后的新文档）；
 *  3. 回调登记表 window.__jsbCallbacks[id]，原生通过 __jsbCallbacks[id](resultJson) 回传；
 *  4. **回调必达**：成功 / 失败 / 取消 / 超时都回调，且只回调一次，禁止静默；
 *  5. 未实现的方法不得出现在 JSBridgeKeys；被调用时回调 { code: -1, errorMsg: 'method not implemented' }。
 */
;(function (window) {
  'use strict';

  var NATIVE_OBJECT = '__amapNative';
  var CALLBACK_REGISTRY = '__jsbCallbacks';
  var CALLBACK_PREFIX = '__jsb_cb_';
  var seq = 0;

  /** 已实现方法（5+1），与原生 @JavascriptInterface 一一对应。 */
  var SUPPORTED = {
    getCurrentLocation: true,
    getSystemInfo: true,
    makePhoneCall: true,
    setClipboard: true,
    setTitle: true,
    popWindow: true
  };

  /**
   * 超时兜底（毫秒）。
   * - getCurrentLocation：原生侧 3.5s 返回 error="1"，JS 兜底 4.5s（超出契约 4s 窗口后仍必达）；
   *   兜底载荷沿用定位契约形态 { error, longitude, latitude }，不退回 code 形态。
   * - 其他方法：统一 { code, errorMsg } 形态。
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
        cb({ code: -1, errorMsg: 'native bridge unavailable: ' + method });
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
        settle({ error: '1', errorMsg: 'jsbridge timeout: ' + method, longitude: null, latitude: null });
      } else {
        settle({ code: -2, errorMsg: 'jsbridge timeout: ' + method });
      }
    }, timeout.ms);

    try {
      native[method](id, JSON.stringify(params == null ? {} : params));
    } catch (e) {
      settle({ code: -1, errorMsg: 'invoke failed: ' + ((e && e.message) || e) });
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
      // 契约 §4.8.3：未实现方法必须回调明确错误，禁止静默
      if (normalized.cb) {
        normalized.cb({ code: -1, errorMsg: 'method not implemented' });
      }
      return;
    }
    invokeNative(method, normalized.params, normalized.cb);
  }

  /**
   * 页面侧调用入口：挂载 window.JSBridge / window.JSBridgeKeys 后执行 main。
   * 重复注入场景下保持幂等（不重复挂载）。
   */
  function loadJSBridge(main) {
    if (!window.JSBridge || !window.JSBridgeKeys) {
      var JSBridge = {
        call: call,

        getCurrentLocation: function (params, cb) {
          var n = normalize(params, cb);
          call('getCurrentLocation', n.params, n.cb);
        },

        getSystemInfo: function (cb) {
          call('getSystemInfo', {}, typeof cb === 'function' ? cb : null);
        },

        makePhoneCall: function (params, cb) {
          var n = normalize(params, cb);
          var payload = n.params;
          if (typeof payload === 'string') {
            payload = { number: payload };
          }
          call('makePhoneCall', payload, n.cb);
        },

        setClipboard: function (params, cb) {
          var n = normalize(params, cb);
          call('setClipboard', n.params, n.cb);
        },

        setTitle: function (params, cb) {
          var n = normalize(params, cb);
          call('setTitle', n.params, n.cb);
        },

        popWindow: function (cb) {
          call('popWindow', {}, typeof cb === 'function' ? cb : null);
        }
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