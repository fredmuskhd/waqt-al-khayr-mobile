abstract interface class NeedAvailabilityReader {
  Future<double> getAvailableQuantity(String needId);
}
