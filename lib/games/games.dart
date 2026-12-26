import 'activity.dart';
import 'la_mesa/table.dart';
import 'mi_pecera/aquarium.dart';

final games = [
  ActivityInfo('Mi pecera', AquariumActivity.new, AquariumActivity.pose),
  ActivityInfo('La mesa', TableActivity.new, TableActivity.pose),
];
