import 'dart:async';
//import 'dart:developer' as developer;
import 'package:http/http.dart' as http;
import 'package:logging/logging.dart';
import 'package:squawker/client/headers.dart';
import 'package:squawker/database/repository.dart';

class XRegularAccount {
  static final log = Logger('XRegularAccount');

  static Future<http.Response> fetch(Uri uri,
      {Map<String, String>? headers,
      required Logger log,
      required Map<dynamic, dynamic> authHeader}) async {
    //log.info('Fetching $uri');

    final baseHeaders = await TwitterHeaders.getHeaders(uri);

    Map<String, String> h = {
      ...?headers,
      ...baseHeaders
    };
    /*
    developer.log('*** request headers:');
    for (String k in h.keys) {
      developer.log('$k=${h[k]}');
    }
    developer.log('************');
    */
    var response = await http.get(uri, headers: h);
    /*
    developer.log('*** response headers:');
    for (String k in response.headers.keys) {
      developer.log('$k=${response.headers[k]}');
    }
    developer.log('************');
    */
    /*
    developer.log('*** response body:');
    //debugPrint(response.body);
    developer.log(response.body);
    developer.log('************');
    */
    return response;
  }

  static Future<void> deleteAccount(String username) async {
    var database = await Repository.writable();
    await database.delete(tableAccounts, where: 'id = ?', whereArgs: [username]);
  }
}
