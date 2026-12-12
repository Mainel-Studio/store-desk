import '../ports/price_writing.dart';
import 'apple/apple_price_planner.dart';
import 'google/google_price_planner.dart';

/// Los planes de precios de las tiendas que hay. Una tienda nueva añade
/// aquí el suyo.
const kPricePlanners = PricePlanners([
  ApplePricePlanner(),
  GooglePricePlanner(),
]);
