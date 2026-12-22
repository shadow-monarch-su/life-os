import 'package:drift/drift.dart';

/// Reactive multi-table query helper built on Drift's official `tableUpdates`.
///
/// Immediately emits the current snapshot via [loader], then re-evaluates and
/// emits whenever ANY table in [tables] receives an insert, update, or delete
/// (including inside transactions) without sentinel-query deduplication.
Stream<T> watchTables<T>(
  GeneratedDatabase db,
  Iterable<ResultSetImplementation<dynamic, dynamic>> tables,
  Future<T> Function() loader,
) async* {
  yield await loader();
  final query = TableUpdateQuery.onAllTables(tables.toList());
  await for (final _ in db.tableUpdates(query)) {
    yield await loader();
  }
}
