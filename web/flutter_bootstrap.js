{{flutter_js}}
{{flutter_build_config}}
_flutter.loader.load({
  config: {
    // Utilise le bundle CanvasKit local plutôt que le CDN (pas de réseau).
    canvasKitBaseUrl: "canvaskit/",
  },
});
