import 'activity.dart';
import 'el_huerto/garden_activity.dart';
import 'la_mesa/table.dart';
import 'mi_pecera/aquarium.dart';

final games = [
  ActivityInfo('Mi pecera', AquariumActivity.new, AquariumActivity.pose),
  ActivityInfo('La mesa', TableActivity.new, TableActivity.pose),
  ActivityInfo('El huerto', GardenActivity.new, GardenActivity.pose),
];
