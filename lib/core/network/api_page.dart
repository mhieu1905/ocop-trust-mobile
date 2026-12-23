import 'api_envelope.dart';

typedef ApiPage<T> = ({List<T> items, bool hasNextPage});

ApiPage<T> apiPageFromEnvelope<T>(
  ApiEnvelope<List<T>> response, {
  required int page,
  required int limit,
}) {
  final pagination = response.pagination;
  return (
    items: response.data,
    hasNextPage: response.data.isNotEmpty &&
        (pagination == null
            ? response.data.length >= limit
            : page < pagination.totalPage || page * limit < pagination.total),
  );
}
