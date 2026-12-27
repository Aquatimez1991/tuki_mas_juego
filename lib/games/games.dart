import 'a_dormir/bedtime.dart';
import 'activity.dart';
import 'el_armario/wardrobe.dart';
import 'el_autobus/bus.dart';
import 'el_cohete/rocket.dart';
import 'el_huerto/garden_activity.dart';
import 'la_banda/band.dart';
import 'la_mesa/table.dart';
import 'la_tienda/shop.dart';
import 'mi_pecera/aquarium.dart';

final games = [
  ActivityInfo('Mi pecera', AquariumActivity.new, AquariumActivity.pose),
  ActivityInfo('La mesa', TableActivity.new, TableActivity.pose),
  ActivityInfo('El huerto', GardenActivity.new, GardenActivity.pose),
  ActivityInfo('El autobús', BusActivity.new, BusActivity.pose),
  ActivityInfo('A dormir', BedtimeActivity.new, BedtimeActivity.pose),
  ActivityInfo('El armario', WardrobeActivity.new, WardrobeActivity.pose),
  ActivityInfo('La tienda', ShopActivity.new, ShopActivity.pose),
  ActivityInfo('El cohete', RocketActivity.new, RocketActivity.pose),
  ActivityInfo('La banda', BandActivity.new, BandActivity.pose),
];
