{{flutter_js}}
{{flutter_build_config}}

(function () {
  var buildMeta = document.querySelector('meta[name="runanalyzer-build-id"]');
  var buildId = buildMeta ? buildMeta.getAttribute('content') : '';
  var isVersioned = buildId && buildId !== '__BUILD_ID__';
  var assetPrefix = isVersioned ? ('v/' + buildId + '/') : '';

  var config = {};
  if (isVersioned) {
    config.entrypointBaseUrl = assetPrefix;
    config.assetBase = assetPrefix;
    if (_flutter.buildConfig && _flutter.buildConfig.useLocalCanvasKit) {
      config.canvasKitBaseUrl = assetPrefix + 'canvaskit/';
    }
  }

  _flutter.loader.load({
    config: config,
    serviceWorkerSettings: {
      serviceWorkerVersion: {{flutter_service_worker_version}},
    },
  });
})();
