// Puente con web/push.js (solo en la web).
import 'dart:js_interop';

@JS('marbelPush')
external _MarbelPush? get _push;

extension type _MarbelPush._(JSObject _) implements JSObject {
  external bool soportado();
  external bool necesitaInstalar();
  external String permiso();
  external JSPromise<JSString> activar(String clave);
  external JSPromise<JSString> actual();
  external JSPromise<JSString> desactivar();
  external void mostrarInstalar();
}

bool soportado() => _push?.soportado() ?? false;
bool necesitaInstalar() => _push?.necesitaInstalar() ?? false;
String permiso() => _push?.permiso() ?? 'unsupported';
Future<String> activar(String clave) async => (await _push!.activar(clave).toDart).toDart;
Future<String> actual() async => _push == null ? '' : (await _push!.actual().toDart).toDart;
void mostrarInstalar() => _push?.mostrarInstalar();
Future<String> desactivar() async => _push == null ? '' : (await _push!.desactivar().toDart).toDart;

@JS('marbelDescargar')
external void _descargar(String nombre, String texto);

/// Descarga un archivo de texto (web/push.js).
void descargar(String nombre, String texto) => _descargar(nombre, texto);

@JS('marbelHuecoAbajo')
external JSNumber? _huecoAbajo();

/// Hueco de abajo del iPhone (rayita de inicio), en píxeles lógicos (web/push.js).
double huecoAbajo() {
  try {
    return _huecoAbajo()?.toDartDouble ?? 0;
  } catch (_) {
    return 0;
  }
}

@JS('history')
external _Historia get _historia;

extension type _Historia._(JSObject _) implements JSObject {
  external void replaceState(JSAny? datos, String titulo, String url);
}

/// Cambia la dirección de la barra sin recargar (para quitar códigos de un solo uso).
void limpiarUrl(String url) => _historia.replaceState(null, '', url);
