import 'package:m3u_tv/services/domain_models.dart';

/// Pure programme lookups behind the timeline guide's D-pad cursor.
///
/// The guide moves a logical cursor over (row, programme) instead of
/// letting spatial focus traversal pick between hundreds of rendered
/// blocks: left/right step through a row's programmes in order, and
/// up/down land on whatever the adjacent row is airing at the cursor's
/// anchor time, so a vertical run stays in the same time column.
abstract final class EpgGuideNavigation {
  /// The programmes of [programs] (sorted by start) that overlap
  /// [windowStart]..[windowEnd] for at least a minute once clamped to it.
  static List<EpgProgram> inWindow(
    List<EpgProgram> programs,
    DateTime windowStart,
    DateTime windowEnd,
  ) {
    final result = <EpgProgram>[];
    for (final program in programs) {
      if (!program.end.isAfter(windowStart)) continue;
      if (!program.start.isBefore(windowEnd)) break;
      final start = program.start.isBefore(windowStart)
          ? windowStart
          : program.start;
      final end = program.end.isAfter(windowEnd) ? windowEnd : program.end;
      if (end.difference(start).inMinutes < 1) continue;
      result.add(program);
    }
    return result;
  }

  /// Gaps shorter than this are absorbed into the neighboring filler block
  /// instead of becoming a sliver the cursor would have to step through.
  static const _minFillerLength = Duration(minutes: 15);

  /// [programs] (sorted, already clipped by [inWindow]) with every gap
  /// across [windowStart]..[windowEnd] filled by placeholder blocks split
  /// on the hour, so the cursor can walk a row whose cached guide data is
  /// only partial (e.g. the app was idle long enough for the cache to run
  /// out). Mirrors the editor's own `dummy-` gap fill. A row with no data
  /// at all is returned as-is so it keeps its single "No data" cell.
  static List<EpgProgram> withGapsFilled(
    List<EpgProgram> programs,
    DateTime windowStart,
    DateTime windowEnd,
  ) {
    if (programs.isEmpty) return programs;
    final channelId = programs.first.channelId;
    final result = <EpgProgram>[];
    var cursor = windowStart;
    for (final program in programs) {
      if (program.start.isAfter(cursor)) {
        result.addAll(_fillers(channelId, cursor, program.start));
      }
      result.add(program);
      if (program.end.isAfter(cursor)) cursor = program.end;
    }
    if (windowEnd.isAfter(cursor)) {
      result.addAll(_fillers(channelId, cursor, windowEnd));
    }
    return result;
  }

  static List<EpgProgram> _fillers(
    String channelId,
    DateTime start,
    DateTime end,
  ) {
    if (end.difference(start).inMinutes < 1) return const [];
    final bounds = <DateTime>[start];
    var hour = DateTime(start.year, start.month, start.day, start.hour + 1);
    while (hour.isBefore(end)) {
      bounds.add(hour);
      hour = DateTime(hour.year, hour.month, hour.day, hour.hour + 1);
    }
    bounds.add(end);
    // Fold a short leading/trailing piece into its neighbor.
    if (bounds.length > 2 &&
        bounds[1].difference(bounds[0]) < _minFillerLength) {
      bounds.removeAt(1);
    }
    if (bounds.length > 2 &&
        bounds[bounds.length - 1].difference(bounds[bounds.length - 2]) <
            _minFillerLength) {
      bounds.removeAt(bounds.length - 2);
    }
    return [
      for (var i = 0; i + 1 < bounds.length; i++)
        EpgProgram(
          channelId: channelId,
          title: '',
          description: '',
          start: bounds[i],
          end: bounds[i + 1],
          isPlaceholder: true,
        ),
    ];
  }

  /// The programme airing at [time], or the one closest to it when [time]
  /// falls in a gap (ties go to the later programme). Null when empty.
  static EpgProgram? at(List<EpgProgram> programs, DateTime time) {
    EpgProgram? best;
    Duration? bestDistance;
    for (final program in programs) {
      if (!time.isBefore(program.start) && time.isBefore(program.end)) {
        return program;
      }
      final distance = time.isBefore(program.start)
          ? program.start.difference(time)
          : time.difference(program.end);
      if (bestDistance == null || distance <= bestDistance) {
        best = program;
        bestDistance = distance;
      }
    }
    return best;
  }

  static int indexOf(List<EpgProgram> programs, EpgProgram program) =>
      programs.indexWhere((candidate) => candidate.start == program.start);

  static EpgProgram? next(List<EpgProgram> programs, EpgProgram current) {
    final index = indexOf(programs, current);
    if (index < 0) return at(programs, current.end);
    return index + 1 < programs.length ? programs[index + 1] : null;
  }

  static EpgProgram? previous(List<EpgProgram> programs, EpgProgram current) {
    final index = indexOf(programs, current);
    if (index < 0) return null;
    return index > 0 ? programs[index - 1] : null;
  }

  /// The time vertical moves stay aligned with after the cursor lands on
  /// [program] horizontally: "now" while it's airing (so up/down from a
  /// live programme stays on live programmes), otherwise its start, pulled
  /// forward to [visibleStart] when that start is scrolled off-screen.
  static DateTime anchorFor(
    EpgProgram program, {
    required DateTime now,
    required DateTime visibleStart,
  }) {
    if (!now.isBefore(program.start) && now.isBefore(program.end)) return now;
    if (program.start.isBefore(visibleStart) &&
        program.end.isAfter(visibleStart)) {
      return visibleStart;
    }
    return program.start;
  }
}
