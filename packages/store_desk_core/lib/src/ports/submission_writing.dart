// Puerto de los envíos (submissions) de Microsoft Store. Un envío es la
// única forma de cambiar algo de una app en Partner Center: se crea (copia
// del último publicado), se cambia entero con PUT, se suben sus ficheros en
// un ZIP y se confirma (commit) para que pase a certificación.

/// Lo que el dominio necesita de Partner Center para gestionar envíos.
abstract interface class MicrosoftSubmissions {
  /// La app (`GET applications/{id}`), tal cual.
  Future<Map<String, dynamic>> readApp(String storeId);

  Future<Map<String, dynamic>> readSubmission(
      String storeId, String submissionId);

  /// Crea un envío nuevo, copia del último publicado.
  Future<Map<String, dynamic>> createSubmission(String storeId);

  /// Sustituye el envío entero por [submission].
  Future<Map<String, dynamic>> updateSubmission(
      String storeId, String submissionId, Map<String, dynamic> submission);

  /// Confirma el envío: pasa a preprocesado y certificación.
  Future<Map<String, dynamic>> commitSubmission(
      String storeId, String submissionId);

  /// Sube [zip] a la URL de subida del envío (SAS de Azure Blob Storage).
  Future<void> uploadZip(String fileUploadUrl, List<int> zip,
      {void Function(int sent, int total)? onProgress});
}
