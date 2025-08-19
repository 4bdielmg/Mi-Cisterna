import 'package:flutter/material.dart';
import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:water_level/drawer.dart';

class LevelScreen extends StatefulWidget {
  @override
  _LevelScreenState createState() => _LevelScreenState();
}

class _LevelScreenState extends State<LevelScreen> {
  int _distance = 0;
  // Nuevas variables para la animación
  double _animatedLevel = 0.0; // Nivel de 0.0 (vacío) a 1.0 (lleno)
  Timer? _apiTimer;
  Timer? _previewTimer;

  // Define aquí las distancias de tu cisterna en CM
  // Distancia que mide el sensor cuando la cisterna está VACÍA
  final double CISTERNA_DISTANCIA_MAX = 150.0;
  // Distancia que mide el sensor cuando la cisterna está LLENA
  final double CISTERNA_DISTANCIA_MIN = 20.0;

  final apiUrl = TextEditingController(
    text: 'http://192.168.1.10/distance' // Cambia esto por la IP de tu ESP8266
  );

  @override
  void dispose() {
    // Limpia los timers para evitar errores cuando se cierra la pantalla
    _apiTimer?.cancel();
    _previewTimer?.cancel();
    apiUrl.dispose();
    super.dispose();
  }

  void _startWatching() {
    _previewTimer?.cancel(); // Detiene la previsualización si está activa
    _apiTimer?.cancel(); // Detiene el timer anterior si existe

    const halfSec = const Duration(milliseconds: 500);
    _apiTimer = Timer.periodic(halfSec, _updateDistance);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text("Iniciando el llenado de la cisterna...")),
    );
  }

  Future<void> _updateDistance(Timer t) async {
    if (apiUrl.text.isEmpty) return;
    try {
      final response = await _fetchDistance(apiUrl.text);
      final responseJson = json.decode(response.body);
      int newDistance = responseJson['distance'];

      // Actualizamos el estado con los nuevos valores
      setState(() {
        _distance = newDistance;
        // Lógica para calcular el porcentaje de llenado
        double level = (CISTERNA_DISTANCIA_MAX - newDistance) / (CISTERNA_DISTANCIA_MAX - CISTERNA_DISTANCIA_MIN);
        // Usamos clamp para asegurar que el valor esté siempre entre 0 y 1
        _animatedLevel = level.clamp(0.0, 1.0);
      });
    } catch (e) {
      print("Error al obtener la distancia: $e");
      // Opcional: Detener el timer si hay un error
      t.cancel();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error de conexión. Verifica la URL.")),
      );
    }
  }

  Future<http.Response> _fetchDistance(String url) {
    return http.get(Uri.parse(url));
  }

  // Nueva función para el botón de previsualización
  void _startPreviewAnimation() {
    _apiTimer?.cancel(); // Detiene el monitoreo en vivo
    _previewTimer?.cancel(); // Reinicia el timer de previsualización

    setState(() {
      _animatedLevel = 0.20; // Empezamos desde 40%
    });
    
    // Timer que se ejecuta cada 50 milisegundos para crear una animación fluida
    _previewTimer = Timer.periodic(const Duration(milliseconds: 50), (timer) {
      setState(() {
        // Aumentamos el nivel poco a poco
        _animatedLevel += 0.01;
        if (_animatedLevel >= 1.0) {
          _animatedLevel = 1.0;
          timer.cancel(); // Detenemos el timer cuando se llena
        }
      });
    });
  }

  // Nuevo Widget para la animación de la cisterna
  Widget _buildWaterTankAnimation() {
    final screenHeight = MediaQuery.of(context).size.height;
    final tankHeight = screenHeight * 0.3; // La cisterna ocupará el 30% de la altura

    return Container(
      width: 200,
      height: tankHeight,
      decoration: BoxDecoration(
        border: Border.all(color: Colors.blueGrey, width: 4),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Stack(
        children: [
          // El agua que se llena (capa inferior)
          Align(
            alignment: Alignment.bottomCenter,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 400),
              width: double.infinity,
              height: tankHeight * _animatedLevel, // La altura depende del nivel
              color: Colors.lightBlue.withOpacity(0.7),
            ),
          ),
          // El texto que muestra el porcentaje (capa superior)
          Center(
            child: Text(
              "${(_animatedLevel * 100).toStringAsFixed(1)}%",
              style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold, color: Colors.black.withOpacity(0.8)),
            ),
          )
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Nivel de Agua'),
      ),
      drawer: AppDrawer(),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              // Widget de la animación
              _buildWaterTankAnimation(),
              SizedBox(height: 30),
              Text(
                'Distancia medida: $_distance cms',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              SizedBox(height: 20),
              TextField(
                controller: apiUrl,
                decoration: InputDecoration(
                  labelText: 'API URL del Sensor',
                  border: OutlineInputBorder(),
                ),
              ),
              SizedBox(height: 20),
              // Botón para la previsualización
              ElevatedButton(
                onPressed: _startPreviewAnimation,
                child: Text('Previsualizar Animación'),
                style: ElevatedButton.styleFrom(
                  padding: EdgeInsets.symmetric(horizontal: 30, vertical: 15),
                ),
              ),
            ],
          ),
        ),
      ),
      // El botón flotante ahora inicia el monitoreo en vivo
      floatingActionButton: FloatingActionButton(
        onPressed: _startWatching,
        tooltip: 'Iniciar Monitoreo',
        child: Icon(Icons.play_arrow),
      ),
    );
  }
}