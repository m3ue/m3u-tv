/// On-screen channel logos sampled in 320 by 180 reference frames.
/// Each crop and detection threshold is calibrated for that broadcast.
const liveAdProfiles = <String, LiveAdProfile>{
  'ziggo sport': LiveAdProfile('ziggo_sport_logo.npz', 267, 6, 46, 15, 0.4),
  'espn 1': LiveAdProfile('ad-logos/espn-1.npz', 275, 13, 31, 9, 0.53),
  'espn 2': LiveAdProfile('ad-logos/espn-2.npz', 275, 11, 31, 9, 0.54),
  'espn 3': LiveAdProfile('ad-logos/espn-3.npz', 272, 11, 34, 9, 0.39),
  'espn 4': LiveAdProfile('ad-logos/espn-4.npz', 272, 11, 39, 9, 0.49),
  'ziggo sport 2': LiveAdProfile(
    'ad-logos/ziggo-sport-2.npz',
    265,
    7,
    46,
    9,
    0.57,
  ),
  'ziggo sport 3': LiveAdProfile(
    'ad-logos/ziggo-sport-3.npz',
    268,
    9,
    43,
    11,
    0.58,
  ),
  'ziggo sport 4': LiveAdProfile(
    'ad-logos/ziggo-sport-4.npz',
    270,
    9,
    41,
    9,
    0.39,
  ),
  'ziggo sport 5': LiveAdProfile(
    'ad-logos/ziggo-sport-5.npz',
    268,
    7,
    48,
    9,
    0.76,
  ),
  'ziggo sport 6': LiveAdProfile(
    'ad-logos/ziggo-sport-6.npz',
    270,
    9,
    41,
    9,
    0.61,
  ),
  'viaplay tv+': LiveAdProfile(
    'ad-logos/viaplay-tv-plus.npz',
    263,
    9,
    50,
    13,
    0.5,
  ),
  'viaplay tv': LiveAdProfile('ad-logos/viaplay-tv.npz', 266, 9, 47, 13, 0.6),
  'eurosport 1 nl': LiveAdProfile(
    'ad-logos/eurosport-1-nl.npz',
    263,
    8,
    45,
    8,
    0.5,
  ),
  'eurosport 2 nl': LiveAdProfile(
    'ad-logos/eurosport-2-nl.npz',
    263,
    8,
    42,
    8,
    0.45,
  ),
  'sky sports f1': LiveAdProfile(
    'ad-logos/sky-sports-f1.npz',
    285,
    12,
    26,
    10,
    0.27,
  ),
  'sky sports premier league': LiveAdProfile(
    'ad-logos/sky-sports-premier-league.npz',
    285,
    12,
    26,
    8,
    0.55,
  ),
  'sky sports football': LiveAdProfile(
    'ad-logos/sky-sports-football.npz',
    285,
    10,
    26,
    12,
    0.26,
  ),
  'sky sports tennis': LiveAdProfile(
    'ad-logos/sky-sports-tennis.npz',
    285,
    10,
    26,
    12,
    0.55,
  ),
  'tnt sports 1': LiveAdProfile(
    'ad-logos/tnt-sports-1.npz',
    272,
    8,
    35,
    11,
    0.51,
  ),
  'tnt sports 3': LiveAdProfile(
    'ad-logos/tnt-sports-3.npz',
    272,
    6,
    37,
    11,
    0.4,
  ),
  'tnt sports 4': LiveAdProfile(
    'ad-logos/tnt-sports-4.npz',
    272,
    8,
    35,
    9,
    0.57,
  ),
};

class LiveAdProfile {
  const LiveAdProfile(
    this.template,
    this.x,
    this.y,
    this.width,
    this.height,
    this.threshold,
  );

  final String template;
  final int x;
  final int y;
  final int width;
  final int height;
  final double threshold;

  Map<String, Object> toJson() => {
    'template': template,
    'x': x,
    'y': y,
    'width': width,
    'height': height,
    'threshold': threshold,
  };
}
