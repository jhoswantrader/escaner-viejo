

import 'dart:async';

import 'dart:convert';

import 'dart:math';



import 'package:flutter/material.dart';

import 'package:http/http.dart' as http;

import 'package:mobile_scanner/mobile_scanner.dart';

import 'package:shared_preferences/shared_preferences.dart';



const String servidor = 'http://172.16.12.131:8765';

const String tokenRemoto = '30568608';



const String claveLotePendiente = 'escaner_lote_pendiente_v1';

const Duration intervaloReintento = Duration(seconds: 3);



void main() {

  runApp(const EscanerIntegraApp());

}



class EscanerIntegraApp extends StatelessWidget {

  const EscanerIntegraApp({super.key});



  @override

  Widget build(BuildContext context) {

    return MaterialApp(

      title: 'Escáner Integra',

      debugShowCheckedModeBanner: false,

      theme: ThemeData(

        colorScheme: ColorScheme.fromSeed(

          seedColor: const Color(0xFF145DA0),

        ),

        useMaterial3: true,

      ),

      home: const EscanerPage(),

    );

  }

}



class ProductoFila {

  final TextEditingController producto = TextEditingController();

  final TextEditingController pantalla = TextEditingController();

  bool core = false;
  bool display = false;



  void dispose() {

    producto.dispose();

    pantalla.dispose();

  }

}



class EscanerPage extends StatefulWidget {

  const EscanerPage({super.key});



  @override

  State<EscanerPage> createState() => _EscanerPageState();

}



class _EscanerPageState extends State<EscanerPage> {

  final List<ProductoFila> filas =

      List.generate(10, (_) => ProductoFila());



  bool enviando = false;

  bool recuperando = true;

  String estado = 'Consultando conexión…';



  Map<String, dynamic>? lotePendiente;

  bool procesoIniciado = false;



  @override

  void initState() {

    super.initState();

    consultarEstado();

    recuperarLotePendiente();

  }



  @override

  void dispose() {

    for (final fila in filas) {

      fila.dispose();

    }

    super.dispose();

  }



  String generarIdLote() {

    final aleatorio = Random.secure();

    final parteAleatoria = List.generate(

      16,

      (_) => aleatorio.nextInt(16).toRadixString(16),

    ).join();



    return '${DateTime.now().microsecondsSinceEpoch}-$parteAleatoria';

  }



  Future<SharedPreferences> obtenerPreferencias() async {

    return SharedPreferences.getInstance();

  }



  Future<void> consultarEstado() async {

    try {

      final respuesta = await http

          .get(Uri.parse('$servidor/estado'))

          .timeout(const Duration(seconds: 4));



      if (!mounted) return;



      if (respuesta.statusCode == 200) {

        final datos =

            jsonDecode(respuesta.body) as Map<String, dynamic>;

        final estadoServidor =

            datos['estado']?.toString() ?? 'Conectado';



        setState(() {

          if (enviando) {

            estado = 'Lote conservado; $estadoServidor';

          } else {

            estado = estadoServidor;

          }

        });

      } else {

        setState(() {

          estado = 'Servidor respondió: ${respuesta.statusCode}';

        });

      }

    } catch (_) {

      if (!mounted) return;

      setState(() {

        estado = 'Sin conexión. Revisa Wi-Fi, servidor y firewall.';

      });

    }

  }



  Future<void> recuperarLotePendiente() async {

    try {

      final preferencias = await obtenerPreferencias();

      final guardado = preferencias.getString(claveLotePendiente);



      if (guardado != null && guardado.isNotEmpty) {

        final decodificado =

            jsonDecode(guardado) as Map<String, dynamic>;



        final productos = decodificado['productos'];

        final id = decodificado['id'];



        if (id is String &&

            id.isNotEmpty &&

            productos is List &&

            productos.isNotEmpty &&

            productos.length <= 10) {

          lotePendiente = decodificado;



          for (var i = 0; i < productos.length; i++) {

            final item = productos[i];



            if (item is! Map) continue;



            filas[i].producto.text =

                item['producto']?.toString() ?? '';

            filas[i].pantalla.text =

                item['pantalla']?.toString() ?? '';

            filas[i].core = item['core'] == true;
            filas[i].display = item['display'] == true;

          }



          if (mounted) {

            setState(() {

              estado = 'Lote recuperado; reintentando envío…';

            });

          }

        }

      }

    } catch (e) {

      if (mounted) {

        setState(() {

          estado = 'No se pudo recuperar el lote guardado.';

        });

      }

    } finally {

      if (mounted) {

        setState(() => recuperando = false);

      }

    }



    if (mounted && lotePendiente != null) {

      await procesarLotePendiente();

    }

  }



  Future<void> escanearCodigo(String titulo, int indice, bool esProducto) async {

    if (enviando || recuperando) return;



    final codigo = await showDialog<String>(

      context: context,

      barrierDismissible: false,

      builder: (dialogContext) {

        bool detectado = false;



        return AlertDialog(

          title: Text(titulo),

          content: SizedBox(

            width: 360,

            height: 360,

            child: ClipRRect(

              borderRadius: BorderRadius.circular(12),

              child: MobileScanner(

                onDetect: (capture) {

                  if (detectado) return;



                  for (final barcode in capture.barcodes) {

                    final valor = barcode.rawValue?.trim();



                    if (valor != null && valor.isNotEmpty) {

                      detectado = true;

                      Navigator.of(dialogContext).pop(valor);

                      break;

                    }

                  }

                },

              ),

            ),

          ),

          actions: [

            TextButton(

              onPressed: () => Navigator.of(dialogContext).pop(),

              child: const Text('Cancelar'),

            ),

          ],

        );

      },

    );



    if (codigo != null && mounted) {

      setState(() {

        if (esProducto) {

          filas[indice].producto.text = codigo;

        } else {

          filas[indice].pantalla.text = codigo;

        }

      });

    }

  }



  Future<void> escanearProducto(int indice) async {

    await escanearCodigo(

      'Escanear producto ${indice + 1}',

      indice,

      true,

    );

  }



  Future<void> escanearPantalla(int indice) async {

    await escanearCodigo(

      'Escanear pantalla ${indice + 1}',

      indice,

      false,

    );

  }



  Future<void> enviarLote() async {

    if (enviando || recuperando) return;



    if (lotePendiente != null) {

      ScaffoldMessenger.of(context).showSnackBar(

        const SnackBar(

          content: Text(

            'Ya hay un lote pendiente. Espera a que termine su envío.',

          ),

        ),

      );

      return;

    }



    final productos = <Map<String, dynamic>>[];



    for (var i = 0; i < filas.length; i++) {

      final producto = filas[i].producto.text.trim();

      final pantalla = filas[i].pantalla.text.trim();



      if (producto.isEmpty && pantalla.isEmpty) continue;



      if (producto.isEmpty || pantalla.isEmpty) {

        ScaffoldMessenger.of(context).showSnackBar(

          SnackBar(

            content: Text(

              'Completa producto y pantalla en la fila ${i + 1}.',

            ),

          ),

        );

        return;

      }



      productos.add({

        'producto': producto,

        'pantalla': pantalla,

        'core': filas[i].core,
        'display': filas[i].display,

      });

    }



    if (productos.isEmpty) {

      ScaffoldMessenger.of(context).showSnackBar(

        const SnackBar(

          content: Text(

            'Escanea al menos un producto y una pantalla.',

          ),

        ),

      );

      return;

    }



    final lote = <String, dynamic>{

      'id': generarIdLote(),

      'productos': productos,

    };



    // Guardamos el lote ANTES de intentar enviarlo.

    try {

      final preferencias = await obtenerPreferencias();

      final guardado = await preferencias.setString(

        claveLotePendiente,

        jsonEncode(lote),

      );



      if (!guardado) {

        throw Exception('No se pudo guardar el lote en el teléfono.');

      }

    } catch (e) {

      if (mounted) {

        ScaffoldMessenger.of(context).showSnackBar(

          SnackBar(

            content: Text('No se pudo guardar el lote: $e'),

          ),

        );

      }

      return;

    }



    lotePendiente = lote;

    await procesarLotePendiente();

  }



  Future<void> procesarLotePendiente() async {

    if (procesoIniciado || lotePendiente == null || !mounted) {

      return;

    }



    procesoIniciado = true;



    setState(() {

      enviando = true;

      estado = 'Preparando envío…';

    });



    try {

      final lote = lotePendiente!;

      final id = lote['id'].toString();

      var intento = 0;



      while (mounted && lotePendiente != null) {

        intento++;



        if (mounted) {

          setState(() {

            estado = intento == 1

                ? 'Enviando lote…'

                : 'Servidor ocupado o sin conexión. '

                    'Reintento $intento en curso…';

          });

        }



        try {

          final respuesta = await http

              .post(

                Uri.parse('$servidor/procesar'),

                headers: {

                  'Content-Type': 'application/json; charset=utf-8',

                  'X-Token': tokenRemoto,

                  'X-Lote-ID': id,

                },

                body: jsonEncode({

                  'productos': lote['productos'],

                }),

              )

              .timeout(const Duration(seconds: 12));



          Map<String, dynamic> datos = {};



          try {

            final decodificado = jsonDecode(respuesta.body);

            if (decodificado is Map<String, dynamic>) {

              datos = decodificado;

            }

          } catch (_) {

            // Una respuesta mal formada se trata según su código HTTP.

          }



          if (respuesta.statusCode == 202) {

            // El servidor aceptó el lote. Solo ahora limpiamos el guardado.

            final preferencias = await obtenerPreferencias();

            await preferencias.remove(claveLotePendiente);



            if (!mounted) return;



            // Evita limpiar un lote distinto si el estado cambiara.

            if (lotePendiente?['id'] == id) {

              setState(() {

                lotePendiente = null;



                for (final fila in filas) {

                  fila.producto.clear();

                  fila.pantalla.clear();

                  fila.core = false;
                  fila.display = false;

                }



                enviando = false;

                estado = datos['repetido'] == true

                    ? 'Lote ya aceptado anteriormente.'

                    : 'Lote aceptado por el servidor.';

              });



              ScaffoldMessenger.of(context).showSnackBar(

                SnackBar(

                  content: Text(

                    'Lote aceptado: '

                    '${datos['cantidad'] ?? (lote['productos'] as List).length} '

                    'producto(s).',

                  ),

                ),

              );

            }



            return;

          }



          if (respuesta.statusCode == 409 ||

              respuesta.statusCode >= 500) {

            // El servidor está ocupado o ocurrió un fallo temporal.

            if (mounted) {

              setState(() {

                estado = respuesta.statusCode == 409

                    ? 'Servidor ocupado. Reintentando automáticamente…'

                    : 'Error temporal del servidor. Reintentando…';

              });

            }



            await Future.delayed(intervaloReintento);

            continue;

          }



          // Errores definitivos, por ejemplo token incorrecto o datos inválidos.

          if (mounted) {

            setState(() {

              enviando = false;

              estado = 'Error HTTP ${respuesta.statusCode}. '

                  'El lote sigue guardado en el teléfono.';

            });



            ScaffoldMessenger.of(context).showSnackBar(

              SnackBar(

                content: Text(

                  datos['error']?.toString() ??

                      'Error HTTP ${respuesta.statusCode}. '

                          'Revisa la configuración del servidor.',

                ),

              ),

            );

          }



          return;

        } catch (_) {

          // Timeout, Wi-Fi desconectado o PC temporalmente inaccesible.

          if (mounted) {

            setState(() {

              estado = 'Sin conexión. Lote guardado; '

                  'reintentando en 3 segundos…';

            });

          }



          await Future.delayed(intervaloReintento);

        }

      }

    } finally {

      procesoIniciado = false;



      if (mounted && lotePendiente == null && enviando) {

        setState(() => enviando = false);

      }

    }

  }



  Future<void> reintentarLoteGuardado() async {

    if (procesoIniciado || lotePendiente == null) return;

    await procesarLotePendiente();

  }



  Future<void> limpiar() async {

    if (enviando || recuperando || lotePendiente != null) {

      ScaffoldMessenger.of(context).showSnackBar(

        const SnackBar(

          content: Text(

            'No se puede limpiar mientras haya un lote pendiente.',

          ),

        ),

      );

      return;

    }



    final confirmado = await showDialog<bool>(

      context: context,

      builder: (context) => AlertDialog(

        title: const Text('Limpiar lote'),

        content: const Text('¿Borrar todos los códigos ingresados?'),

        actions: [

          TextButton(

            onPressed: () => Navigator.pop(context, false),

            child: const Text('Cancelar'),

          ),

          FilledButton(

            onPressed: () => Navigator.pop(context, true),

            child: const Text('Limpiar'),

          ),

        ],

      ),

    );



    if (confirmado == true && mounted) {

      setState(() {

        for (final fila in filas) {

          fila.producto.clear();

          fila.pantalla.clear();

          fila.core = false;
          fila.display = false;

        }

      });

    }

  }



  @override

  Widget build(BuildContext context) {

    final bloqueado = enviando || recuperando || lotePendiente != null;



    return Scaffold(

      appBar: AppBar(

        title: const Text('Escáner Integra'),

        actions: [

          IconButton(

            tooltip: 'Actualizar estado',

            onPressed: consultarEstado,

            icon: const Icon(Icons.refresh),

          ),

        ],

      ),

      body: SafeArea(

        child: Column(

          children: [

            Container(

              width: double.infinity,

              padding: const EdgeInsets.all(12),

              color: Theme.of(context).colorScheme.surfaceContainerHighest,

              child: Text(

                'PC: 172.16.12.131:8765\nEstado: $estado',

              ),

            ),

            if (bloqueado)

              const LinearProgressIndicator(minHeight: 3),

            Expanded(

              child: ListView.builder(

                padding: const EdgeInsets.all(12),

                itemCount: filas.length,

                itemBuilder: (context, i) {

                  final fila = filas[i];



                  return Card(

                    margin: const EdgeInsets.only(bottom: 10),

                    child: Padding(

                      padding: const EdgeInsets.all(12),

                      child: Column(

                        crossAxisAlignment: CrossAxisAlignment.start,

                        children: [

                          Text(

                            'Producto ${i + 1}',

                            style: Theme.of(context).textTheme.titleMedium,

                          ),

                          const SizedBox(height: 8),

                          Row(

                            children: [

                              Expanded(

                                child: TextField(

                                  controller: fila.producto,

                                  readOnly: bloqueado,

                                  decoration: const InputDecoration(

                                    labelText: 'Código producto',

                                    border: OutlineInputBorder(),

                                    isDense: true,

                                  ),

                                ),

                              ),

                              IconButton(

                                tooltip: 'Escanear producto',

                                onPressed: bloqueado

                                    ? null

                                    : () => escanearProducto(i),

                                icon: const Icon(Icons.qr_code_scanner),

                              ),

                            ],

                          ),

                          const SizedBox(height: 8),

                          Row(

                            children: [

                              Expanded(

                                child: TextField(

                                  controller: fila.pantalla,

                                  readOnly: bloqueado,

                                  decoration: const InputDecoration(

                                    labelText: 'Código pantalla',

                                    border: OutlineInputBorder(),

                                    isDense: true,

                                  ),

                                ),

                              ),

                              IconButton(

                                tooltip: 'Escanear pantalla',

                                onPressed: bloqueado

                                    ? null

                                    : () => escanearPantalla(i),

                                icon: const Icon(

                                  Icons.document_scanner_outlined,

                                ),

                              ),

                            ],

                          ),

                          CheckboxListTile(

                            contentPadding: EdgeInsets.zero,

                            dense: true,

                            title: const Text('Modo CORE'),

                            value: fila.core,

                            onChanged: bloqueado

                                ? null

                                : (value) {

                                    setState(() {

                                      fila.core = value ?? false;

                                    });

                                  },

                          ),
                          CheckboxListTile(
                            contentPadding: EdgeInsets.zero,
                            dense: true,
                            title: const Text('Modo DISPLAY'),
                            subtitle: const Text('Usa 2_2_Display o 2_2_core_Display'),
                            value: fila.display,
                            onChanged: bloqueado
                                ? null
                                : (value) {
                                    setState(() {
                                      fila.display = value ?? false;
                                    });
                                  },
                          ),

                        ],

                      ),

                    ),

                  );

                },

              ),

            ),

            Padding(

              padding: const EdgeInsets.all(12),

              child: Row(

                children: [

                  Expanded(

                    child: OutlinedButton.icon(

                      onPressed: bloqueado ? null : limpiar,

                      icon: const Icon(Icons.delete_outline),

                      label: const Text('Limpiar'),

                    ),

                  ),

                  const SizedBox(width: 10),

                  Expanded(

                    flex: 2,

                    child: FilledButton.icon(

                      onPressed: recuperando

                          ? null

                          : enviando

                              ? null

                              : lotePendiente != null

                                  ? reintentarLoteGuardado

                                  : enviarLote,

                      icon: enviando

                          ? const SizedBox(

                              width: 18,

                              height: 18,

                              child: CircularProgressIndicator(

                                strokeWidth: 2,

                              ),

                            )

                          : const Icon(Icons.send),

                      label: Text(

                        recuperando

                            ? 'Recuperando…'

                            : enviando

                                ? 'Reintentando…'

                                : lotePendiente != null

                                    ? 'Reintentar envío'

                                    : 'Enviar lote',

                      ),

                    ),

                  ),

                ],

              ),

            ),

          ],

        ),

      ),

    );

  }

}
