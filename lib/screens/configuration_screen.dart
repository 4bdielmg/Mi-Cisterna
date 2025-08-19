import 'package:flutter/material.dart';
import 'package:water_level/drawer.dart';
import 'package:multicast_dns/multicast_dns.dart';
import 'package:water_level/utils.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

const serviceName = '_water-level._tcp';

class ConfigurationScreen extends StatefulWidget {
  @override
  _ConfigurationScreenState createState() => _ConfigurationScreenState();
}

class _ConfigurationScreenState extends State<ConfigurationScreen> {
  bool _connected = false;
  bool _lookingForDevices = false;
  String _deviceIP = '';

  @override
  void initState() {
    super.initState();
    // Eliminado DiscoveryCallbacks y MDnsClient no usados correctamente
  }

  void _setDeviceIP(String host) {
    var address = Utils.parseIpAddress(host);
    setState(() {
      _deviceIP = address?.host ?? '';
      _lookingForDevices = false;
    });
  }

  Future<void> _tryConnect(bool newState) async {
    if (_connected) {
      setState(() {
        _connected = false;
      });
      return;
    }
    try {
      var response = await http.get(Uri.parse('http://$_deviceIP/'));
      var jsonResponse = json.decode(response.body);
      if (jsonResponse['success'] == true) {
        setState(() {
          _connected = true;
        });
      }
    } on FormatException catch (e) {
      print('Error al parsear el json de respuesta');
      print(e);
    } catch (e) {
      print('No se pudo conectar');
      print(e);
    }
  }

  Future<void> _tryFind() async {
    setState(() {
      _lookingForDevices = true;
    });

    final MDnsClient client = MDnsClient();
    await client.start();

    try {
      await for (final PtrResourceRecord ptr in client.lookup<PtrResourceRecord>(
          ResourceRecordQuery.serverPointer(serviceName))) {
        await for (final SrvResourceRecord srv in client.lookup<SrvResourceRecord>(
            ResourceRecordQuery.service(ptr.domainName))) {
          final String host = srv.target;
          _setDeviceIP(host);
          break;
        }
        break;
      }
    } catch (e) {
      print('Error en la búsqueda mDNS: $e');
    } finally {
      client.stop();
      setState(() {
        _lookingForDevices = false;
      });
    }
  }

  void _stopFind() {
    setState(() {
      _lookingForDevices = false;
    });
  }

  Future<void> _editIPAddress() async {
    var controller = TextEditingController(
      text: _deviceIP,
    );

    var selected = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Ingrese la dirección IP:'),
        content: SingleChildScrollView(
          child: ListBody(
            children: <Widget>[
              TextField(
                controller: controller,
              )
            ],
          ),
        ),
        actions: <Widget>[
          TextButton(
              onPressed: () {
                Navigator.of(context).pop(false);
              },
              child: const Text('Cancelar')),
          TextButton(
              onPressed: () {
                Navigator.of(context).pop(true);
              },
              child: const Text('Aceptar')),
        ],
      ),
    );

    if (selected == true) {
      setState(() {
        _setDeviceIP(controller.text);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Text('Configuración'),
            IconButton(
              icon: Icon(Icons.save),
              onPressed: () {},
            )
          ],
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(48.0),
          child: Theme(
            data: Theme.of(context).copyWith(
              colorScheme: ColorScheme.fromSwatch().copyWith(secondary: Colors.lightGreenAccent),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Text(
                  'CONECTADO',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18.0,
                  ),
                ),
                Switch(
                  value: _connected,
                  onChanged: _tryConnect,
                )
              ],
            ),
          ),
        ),
      ),
      drawer: AppDrawer(),
      body: ListView(
        children: <Widget>[
          ListTile(
            title: const Text('Dirección IP del dispositivo'),
            subtitle: Text(_deviceIP),
            trailing: (_lookingForDevices)
                ? IconButton(icon: Icon(Icons.refresh), onPressed: _stopFind)
                : IconButton(icon: Icon(Icons.search), onPressed: _tryFind),
            onTap: _editIPAddress,
          ),
          ListTile(
            title: const Text('Distancia hacia el nivel máximo de agua (cm)'),
            subtitle: const Text('20'),
          ),
          ListTile(
            title: const Text('Distancia hacia el nivel mínimo de agua (cm)'),
            subtitle: const Text('150'),
          ),
        ],
      ),
    );
  }
}