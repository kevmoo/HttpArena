import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

void main() async {
  final numProcessors = Platform.numberOfProcessors;

  if (!File('/data/dataset.json').existsSync()) {
    print('Error: /data/dataset.json not found');
    exit(1);
  }

  print('Starting dart-raw server with $numProcessors isolates...');

  for (var i = 1; i < numProcessors; i++) {
    Isolate.spawn(_startServer, i);
  }

  _startServer(0);
}

void _startServer(int id) async {
  final server = await HttpServer.bind(
    InternetAddress.anyIPv4,
    8080,
    shared: true,
  );

  final datasetContent = File('/data/dataset.json').readAsStringSync();
  final List<dynamic> dataset = jsonDecode(datasetContent);

  await for (HttpRequest request in server) {
    _handleRequest(request, dataset);
  }
}

Future<void> _handleRequest(HttpRequest request, List<dynamic> dataset) async {
  final response = request.response;
  response.headers.set('Server', 'dart-raw');

  // Default content type
  response.headers.set('Content-Type', 'text/plain; charset=utf-8');

  try {
    final path = request.uri.path;

    switch (path) {
      case '/pipeline':
        response.write('ok');

      case '/baseline11' || '/baseline2':
        final a = int.tryParse(request.uri.queryParameters['a'] ?? '0') ?? 0;
        final b = int.tryParse(request.uri.queryParameters['b'] ?? '0') ?? 0;

        if (request.method == 'POST') {
          final body = await utf8.decoder.bind(request).join();
          final c = int.tryParse(body) ?? 0;
          response.write((a + b + c).toString());
        } else {
          response.write((a + b).toString());
        }

      case '/upload':
        var bytesRead = 0;
        await for (var chunk in request) {
          bytesRead += chunk.length;
        }
        response.write(bytesRead.toString());

      case _ when path.startsWith('/json/'):
        final count = int.tryParse(path.substring(6)) ?? 0;
        final m = int.tryParse(request.uri.queryParameters['m'] ?? '1') ?? 1;

        final items = dataset.take(count).map((item) {
          return {
            ...item as Map<String, dynamic>,
            'total': (item['price'] as int) * (item['quantity'] as int) * m,
          };
        }).toList();

        final jsonBody = jsonEncode({"items": items, 'count': items.length});
        response.headers.set('Content-Type', 'application/json');

        final acceptEncoding = request.headers.value(
          HttpHeaders.acceptEncodingHeader,
        );
        if (acceptEncoding != null && acceptEncoding.contains('gzip')) {
          response.headers.set(HttpHeaders.contentEncodingHeader, 'gzip');
          response.add(gzip.encode(utf8.encode(jsonBody)));
        } else {
          response.write(jsonBody);
        }

      default:
        response.statusCode = HttpStatus.notFound;
    }
  } catch (e) {
    response.statusCode = HttpStatus.internalServerError;
    response.write('Internal Error: $e');
  } finally {
    await response.close();
  }
}
