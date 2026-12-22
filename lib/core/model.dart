// Données de conception. Le format de fichier est décrit dans docs/FORMAT.md.
import 'dart:math' as math;

import 'geometry.dart';

const int kSchemaVersion = 2;

enum OpeningType { door, window }

/// Porte ou fenêtre, repérée par la distance de son centre au début du mur.
class Opening {
  Opening({
    required this.id,
    required this.type,
    required this.offset,
    required this.width,
    required this.height,
    this.sill = 0,
    this.hingeAtEnd = false,
    this.swingOtherSide = false,
  });

  final int id;
  final OpeningType type;
  double offset;
  double width;
  double height;
  double sill;
  bool hingeAtEnd;
  bool swingOtherSide;

  Opening copy({int? id, double? offset}) => Opening(
        id: id ?? this.id,
        type: type,
        offset: offset ?? this.offset,
        width: width,
        height: height,
        sill: sill,
        hingeAtEnd: hingeAtEnd,
        swingOtherSide: swingOtherSide,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'offset': offset,
        'width': width,
        'height': height,
        'sill': sill,
        'hingeAtEnd': hingeAtEnd,
        'swingOtherSide': swingOtherSide,
      };

  factory Opening.fromJson(Map<String, dynamic> j) => Opening(
        id: (j['id'] as num).toInt(),
        type: OpeningType.values.byName(j['type'] as String),
        offset: (j['offset'] as num).toDouble(),
        width: _positive(j['width'], 'width'),
        height: _positive(j['height'], 'height'),
        sill: (j['sill'] as num).toDouble(),
        hingeAtEnd: j['hingeAtEnd'] as bool? ?? false,
        swingOtherSide: j['swingOtherSide'] as bool? ?? false,
      );
}

/// Nom donné à la pièce qui contient ce point.
class RoomLabel {
  RoomLabel({required this.point, required this.name});
  Vec2 point;
  String name;

  Map<String, dynamic> toJson() => {
        'point': [point.x, point.y],
        'name': name,
      };

  factory RoomLabel.fromJson(Map<String, dynamic> j) =>
      RoomLabel(point: _vec(j['point']), name: j['name'] as String);
}

class Wall {
  Wall({
    required this.id,
    required this.start,
    required this.end,
    this.thickness = 0.15,
    this.height = 2.8,
    this.material = 'peinture',
    this.structural = true,
    List<Opening>? openings,
  }) : openings = openings ?? <Opening>[];

  final List<Opening> openings;

  final int id;
  Vec2 start;
  Vec2 end;
  double thickness;
  double height;
  String material;
  bool structural;

  double get length => start.distanceTo(end);

  /// Orientation en degrés, de 0 à 360 (0 = vers l'est, sens horaire à l'écran).
  double get angleDegrees {
    final d = end - start;
    final a = math.atan2(d.y, d.x) * 180 / math.pi;
    return a < 0 ? a + 360 : a;
  }

  Wall copyWith({int? id, Vec2? start, Vec2? end}) => Wall(
        id: id ?? this.id,
        start: start ?? this.start,
        end: end ?? this.end,
        thickness: thickness,
        height: height,
        material: material,
        structural: structural,
        openings: [for (final o in openings) o.copy()],
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'start': [start.x, start.y],
        'end': [end.x, end.y],
        'thickness': thickness,
        'height': height,
        'material': material,
        'structural': structural,
        'openings': [for (final o in openings) o.toJson()],
      };

  factory Wall.fromJson(Map<String, dynamic> j) => Wall(
        id: (j['id'] as num).toInt(),
        start: _vec(j['start']),
        end: _vec(j['end']),
        thickness: _positive(j['thickness'], 'thickness'),
        height: _positive(j['height'], 'height'),
        material: j['material'] as String? ?? 'peinture',
        structural: j['structural'] as bool? ?? true,
        openings: [
          for (final o in (j['openings'] as List?) ?? const [])
            Opening.fromJson(o as Map<String, dynamic>)
        ],
      );
}

Vec2 _vec(dynamic v) {
  if (v is! List || v.length != 2) {
    throw const FormatException('Point invalide');
  }
  final x = (v[0] as num).toDouble();
  final y = (v[1] as num).toDouble();
  if (!x.isFinite || !y.isFinite) throw const FormatException('Point invalide');
  return Vec2(x, y);
}

double _positive(dynamic v, String name) {
  final d = (v as num).toDouble();
  if (!d.isFinite || d <= 0) throw FormatException('Valeur invalide : $name');
  return d;
}

class Level {
  Level({
    required this.name,
    this.elevation = 0,
    this.height = 2.8,
    List<Wall>? walls,
    List<RoomLabel>? labels,
  })  : walls = walls ?? <Wall>[],
        labels = labels ?? <RoomLabel>[];

  final List<RoomLabel> labels;

  String name;
  double elevation;
  double height;
  final List<Wall> walls;

  Wall? wallById(int id) {
    for (final w in walls) {
      if (w.id == id) return w;
    }
    return null;
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'elevation': elevation,
        'height': height,
        'walls': [for (final w in walls) w.toJson()],
        'labels': [for (final l in labels) l.toJson()],
      };

  factory Level.fromJson(Map<String, dynamic> j) => Level(
        name: j['name'] as String,
        elevation: (j['elevation'] as num).toDouble(),
        height: _positive(j['height'], 'height'),
        walls: [
          for (final w in j['walls'] as List)
            Wall.fromJson(w as Map<String, dynamic>)
        ],
        labels: [
          for (final l in (j['labels'] as List?) ?? const [])
            RoomLabel.fromJson(l as Map<String, dynamic>)
        ],
      );
}

class Project {
  Project({
    required this.id,
    required this.name,
    List<Level>? levels,
    this.nextId = 1,
    this.gridStep = 0.25,
    DateTime? updatedAt,
  })  : levels = levels ?? [Level(name: 'Rez-de-chaussée')],
        updatedAt = updatedAt ?? DateTime.now();

  final String id;
  String name;
  final List<Level> levels;
  int nextId;
  double gridStep;
  DateTime updatedAt;

  int takeId() => nextId++;

  Map<String, dynamic> toJson() => {
        'format': 'archizeph',
        'schemaVersion': kSchemaVersion,
        'id': id,
        'name': name,
        'nextId': nextId,
        'gridStep': gridStep,
        'updatedAt': updatedAt.toIso8601String(),
        'levels': [for (final l in levels) l.toJson()],
      };

  factory Project.fromJson(Map<String, dynamic> j) {
    if (j['format'] != 'archizeph') {
      throw const FormatException("Ce n'est pas un projet ARCHIZEPH");
    }
    final version = (j['schemaVersion'] as num).toInt();
    if (version > kSchemaVersion) {
      throw const FormatException('Projet créé par une version plus récente');
    }
    final levels = [
      for (final l in j['levels'] as List)
        Level.fromJson(l as Map<String, dynamic>)
    ];
    if (levels.isEmpty) throw const FormatException('Projet sans niveau');
    return Project(
      id: j['id'] as String,
      name: j['name'] as String,
      nextId: (j['nextId'] as num).toInt(),
      gridStep: _positive(j['gridStep'], 'gridStep'),
      updatedAt: DateTime.parse(j['updatedAt'] as String),
      levels: levels,
    );
  }
}
