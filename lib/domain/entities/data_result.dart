import 'package:equatable/equatable.dart';

/// Wraps repository data with its freshness so the UI can label offline cache.
class DataResult<T> extends Equatable {
  const DataResult({required this.data, required this.isFromCache});

  final T data;
  final bool isFromCache;

  @override
  List<Object?> get props => [data, isFromCache];
}
