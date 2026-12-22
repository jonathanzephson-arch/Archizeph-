// Dessin du plan : grille, règles, murs, cotes, repères.
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/geometry.dart';
import '../core/joints.dart';
import '../core/model.dart';
import '../core/rooms.dart';
import '../core/snapping.dart';
import '../state/editor_controller.dart';

const double kRuler = 24;

/// Conversion entre mètres et pixels.
class PlanView {
  double scale = 60;
  Offset origin = const Offset(60, 80);

  Offset toScreen(Vec2 p) => origin + Offset(p.x * scale, p.y * scale);
  Vec2 toWorld(Offset o) => Vec2((o.dx - origin.dx) / scale, (o.dy - origin.dy) / scale);

  void zoomAt(Offset focal, double newScale) {
    final s = newScale.clamp(8.0, 400.0).toDouble();
    origin = focal - (focal - origin) * (s / scale);
    scale = s;
  }
}

String metres(double v) => '${v.toStringAsFixed(2).replaceAll('.', ',')} m';

class PlanPainter extends CustomPainter {
  PlanPainter(this.c, this.view) : super(repaint: c);
  final EditorController c;
  final PlanView view;

  static const _accent = Color(0xFF4CC3DF);
  static const _wall = Color(0xFFDDE7EC);
  static const _muted = Color(0xFF8CA0AB);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFF10181D));
    _grid(canvas, size);
    final rooms = c.rooms;
    _rooms(canvas, rooms);
    _walls(canvas);
    _openings(canvas);
    _roomNames(canvas, rooms);
    _overlay(canvas);
    _rulers(canvas, size);
  }

  void _grid(Canvas canvas, Size size) {
    var step = c.project.gridStep;
    while (step * view.scale < 10) {
      step *= 2;
    }
    final minor = Paint()..color = const Color(0xFF1A252C);
    final major = Paint()..color = const Color(0xFF2B3B45);
    final from = view.toWorld(Offset.zero);
    final to = view.toWorld(Offset(size.width, size.height));
    bool isMetre(double v) => (v - v.round()).abs() < 1e-6;
    for (var i = (from.x / step).floor(); i <= (to.x / step).ceil(); i++) {
      final x = view.toScreen(Vec2(i * step, 0)).dx;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), isMetre(i * step) ? major : minor);
    }
    for (var j = (from.y / step).floor(); j <= (to.y / step).ceil(); j++) {
      final y = view.toScreen(Vec2(0, j * step)).dy;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), isMetre(j * step) ? major : minor);
    }
  }

  void _rooms(Canvas canvas, List<Room> rooms) {
    final selected = c.roomPoint;
    for (final r in rooms) {
      final path = Path()..addPolygon([for (final q in r.outline) view.toScreen(q)], true);
      final active = selected != null && r.contains(selected);
      canvas.drawPath(path, Paint()..color = active ? const Color(0x554CC3DF) : const Color(0x22A8C7D8));
    }
  }

  void _roomNames(Canvas canvas, List<Room> rooms) {
    for (var i = 0; i < rooms.length; i++) {
      final r = rooms[i];
      final at = view.toScreen(r.label?.point ?? r.center);
      final area = '${r.area.toStringAsFixed(2).replaceAll('.', ',')} m²';
      _text(canvas, r.label?.name ?? 'Pièce ${i + 1}', at - const Offset(0, 8), _wall);
      _text(canvas, area, at + const Offset(0, 8), _muted);
    }
  }

  void _openings(Canvas canvas) {
    for (final w in c.level.walls) {
      final u = (w.end - w.start).normalized;
      final n = u.normal;
      for (final o in w.openings) {
        final a = w.start + u * (o.offset - o.width / 2);
        final b = w.start + u * (o.offset + o.width / 2);
        final half = n * (w.thickness / 2);
        Offset s(Vec2 v) => view.toScreen(v);
        final gap = Path()..addPolygon([s(a + half), s(b + half), s(b - half), s(a - half)], true);
        canvas.drawPath(gap, Paint()..color = const Color(0xFF10181D));
        final line = Paint()
          ..color = o.id == c.openingId ? Colors.amber : _accent
          ..style = PaintingStyle.stroke
          ..strokeWidth = o.id == c.openingId ? 3 : 1.5;
        canvas.drawLine(s(a + half), s(a - half), line);
        canvas.drawLine(s(b + half), s(b - half), line);
        if (o.type == OpeningType.window) {
          canvas.drawLine(s(a + half), s(b + half), line);
          canvas.drawLine(s(a), s(b), line);
          canvas.drawLine(s(a - half), s(b - half), line);
        } else {
          final side = o.swingOtherSide ? n * -1 : n;
          final hinge = o.hingeAtEnd ? b : a;
          final closed = o.hingeAtEnd ? u * -1 : u;
          canvas.drawLine(s(hinge), s(hinge + side * o.width), line);
          final from = math.atan2(closed.y, closed.x);
          var sweep = math.atan2(side.y, side.x) - from;
          if (sweep > math.pi) sweep -= 2 * math.pi;
          if (sweep < -math.pi) sweep += 2 * math.pi;
          canvas.drawArc(Rect.fromCircle(center: s(hinge), radius: o.width * view.scale), from, sweep, false, line);
        }
      }
    }
  }

  void _walls(Canvas canvas) {
    final outlines = wallOutlines(c.level);
    for (final Wall w in c.level.walls) {
      final pts = [for (final p in outlines[w.id]!) view.toScreen(p)];
      final path = Path()..addPolygon(pts, true);
      canvas.drawPath(path, Paint()..color = w.id == c.selectedId && c.openingId == null ? _accent : _wall);
    }
    for (final w in c.level.walls) {
      final dir = (w.end - w.start).normalized;
      final mid = (w.start + w.end) * 0.5 - dir.normal * (w.thickness / 2 + 14 / view.scale);
      if (w.length * view.scale > 46) {
        var angle = math.atan2(dir.y, dir.x);
        if (angle > math.pi / 2 + 0.01 || angle <= -math.pi / 2 + 0.01) angle += math.pi;
        _text(canvas, metres(w.length), view.toScreen(mid), _muted, angle: angle);
      }
    }
    final s = c.selected;
    if (s != null && c.openingId == null) {
      for (final p in [s.start, s.end]) {
        canvas.drawCircle(view.toScreen(p), 9, Paint()..color = _accent);
        canvas.drawCircle(view.toScreen(p), 4, Paint()..color = Colors.black);
      }
    }
  }

  void _overlay(Canvas canvas) {
    final line = Paint()
      ..color = _accent
      ..strokeWidth = 2;
    final a = c.anchor;
    final cur = c.cursor;
    if (a != null) {
      canvas.drawCircle(view.toScreen(a), 6, Paint()..color = _accent);
      if (cur != null) {
        canvas.drawLine(view.toScreen(a), view.toScreen(cur), line);
        _text(canvas, metres(a.distanceTo(cur)), view.toScreen((a + cur) * 0.5) - const Offset(0, 14), _accent);
      }
    }
    final m = c.measureFrom;
    final end = c.measureTo ?? cur;
    if (m != null) {
      canvas.drawCircle(view.toScreen(m), 5, Paint()..color = Colors.amber);
      if (end != null) {
        canvas.drawLine(view.toScreen(m), view.toScreen(end), line..color = Colors.amber);
        _text(canvas, metres(m.distanceTo(end)), view.toScreen((m + end) * 0.5) - const Offset(0, 14), Colors.amber);
      }
    }
    if (cur != null && c.snapKind != SnapKind.none && c.snapKind != SnapKind.grid) {
      canvas.drawRect(
          Rect.fromCenter(center: view.toScreen(cur), width: 14, height: 14),
          Paint()
            ..color = Colors.amber
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2);
    }
  }

  void _rulers(Canvas canvas, Size size) {
    final bg = Paint()..color = const Color(0xFF18242B);
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, kRuler), bg);
    canvas.drawRect(Rect.fromLTWH(0, 0, kRuler, size.height), bg);
    final every = view.scale > 40 ? 1 : (view.scale > 16 ? 5 : 10);
    final tick = Paint()..color = _muted;
    final from = view.toWorld(Offset.zero);
    final to = view.toWorld(Offset(size.width, size.height));
    for (var i = from.x.floor(); i <= to.x.ceil(); i++) {
      final x = view.toScreen(Vec2(i.toDouble(), 0)).dx;
      if (i % every != 0 || x < kRuler) continue;
      canvas.drawLine(Offset(x, kRuler - 6), Offset(x, kRuler), tick);
      _text(canvas, '$i', Offset(x, 9), _muted);
    }
    for (var j = from.y.floor(); j <= to.y.ceil(); j++) {
      final y = view.toScreen(Vec2(0, j.toDouble())).dy;
      if (j % every != 0 || y < kRuler) continue;
      canvas.drawLine(Offset(kRuler - 6, y), Offset(kRuler, y), tick);
      _text(canvas, '$j', Offset(9, y), _muted);
    }
  }

  void _text(Canvas canvas, String s, Offset center, Color color, {double angle = 0}) {
    final tp = TextPainter(
      text: TextSpan(text: s, style: TextStyle(color: color, fontSize: 11)),
      textDirection: TextDirection.ltr,
    )..layout();
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);
    tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant PlanPainter old) => true;
}
