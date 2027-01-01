// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get navHome => '主页';

  @override
  String get navSearch => '搜索';

  @override
  String get navLiveTv => '直播电视';

  @override
  String get navVod => '电影';

  @override
  String get navSeries => '剧集';

  @override
  String get navDvr => '录像';

  @override
  String get navRequests => '请求';

  @override
  String get navNotifications => '通知';

  @override
  String get navSettings => '设置';

  @override
  String get navNowPlaying => '正在播放';

  @override
  String get navMore => '更多';

  @override
  String get notificationsDesktopOpen => '打开';

  @override
  String get appBackToExit => '再次按返回键退出';

  @override
  String get appDeepLinkNotFoundTitle => '无法打开链接';

  @override
  String get appDeepLinkNotFoundBody => '当前播放列表中没有此频道或影片。';

  @override
  String get appRecordingScheduling => '正在安排录制…';

  @override
  String appRecordingScheduled(String title) {
    return '录制已安排：$title';
  }

  @override
  String appRecordingFailed(String error) {
    return '无法安排录制：$error';
  }

  @override
  String get appNotConfigured => '请在设置中连接您的服务';

  @override
  String get cancel => '取消';

  @override
  String get disconnect => '断开连接';

  @override
  String get unknown => '未知';

  @override
  String get admin => '管理员';

  @override
  String get mediaCategoryFilterButton => 'Filter';

  @override
  String get mediaCategorySortButton => '排序';

  @override
  String get mediaCategoryFilterScreenTitle => 'Categories';

  @override
  String get liveTvViewModeList => 'List';

  @override
  String get liveTvViewModeGrid => 'Grid';

  @override
  String get liveTvViewModeEpg => 'EPG';

  @override
  String get liveTvSearchHint => '搜索…';

  @override
  String get liveTvUpcomingAirings => '即将播出';

  @override
  String get liveTvSearchFilterAll => '全部';

  @override
  String get liveTvShowResultsLoading => '正在搜索节目…';

  @override
  String get liveTvOnNow => '正在播出';

  @override
  String liveTvAiringUntil(String time) {
    return '$time 结束';
  }

  @override
  String liveTvAiringTomorrow(String time) {
    return '明天 $time';
  }

  @override
  String liveTvMoreAirings(int count) {
    return '+$count 更多';
  }

  @override
  String get liveTvNoChannels => '暂无可用频道';

  @override
  String get liveTvAllChannels => '全部频道';

  @override
  String get liveTvFavorites => '★ 收藏';

  @override
  String get liveTvNoProgram => '暂无节目信息';

  @override
  String get liveTvNext => '下一个';

  @override
  String get liveTvRecord => '录制';

  @override
  String get liveTvRecording => '录制中';

  @override
  String get liveTvFavorite => '收藏';

  @override
  String get liveTvRemoveFavorite => '取消收藏';

  @override
  String get liveTvCatchupShows => '回看节目';

  @override
  String get catchupShowsEmpty => '暂无可回看节目';

  @override
  String get catchupShowsLoading => '正在加载回看节目…';

  @override
  String get liveTvAddMultiview => '添加到多画面';

  @override
  String get liveTvRemoveMultiview => '从多画面移除';

  @override
  String get liveTvMultiviewFull => '多画面已满（最多 9 路）';

  @override
  String get multiviewTitle => '多画面';

  @override
  String get multiviewEmpty => '暂无频道，在直播列表中长按频道并选择“添加到多画面”';

  @override
  String get multiviewMove => '移动';

  @override
  String get multiviewOpenFullscreen => '全屏打开';

  @override
  String get multiviewMakeFeatured => '设为主画面';

  @override
  String get multiviewPictureInPicture => '画中画';

  @override
  String get multiviewBackToGrid => '返回网格';

  @override
  String get multiviewMute => '静音';

  @override
  String get multiviewUnmute => '取消静音';

  @override
  String get multiviewRemove => '从多画面移除';

  @override
  String get multiviewRetry => '播放失败，选择以重试';

  @override
  String get multiviewCurrentSelection => '当前选择';

  @override
  String get multiviewNew => '新建多画面…';

  @override
  String get multiviewSaveSelection => '保存当前选择…';

  @override
  String get multiviewSaveTo => '保存到多画面…';

  @override
  String multiviewEdit(String name) {
    return '编辑 $name';
  }

  @override
  String get multiviewName => '名称';

  @override
  String get multiviewNameTaken => '已存在同名的多画面';

  @override
  String get multiviewRename => '重命名';

  @override
  String get multiviewDelete => '删除';

  @override
  String multiviewDeleteConfirm(String name) {
    return '删除 $name？';
  }

  @override
  String multiviewChannelCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个频道',
    );
    return '$_temp0';
  }

  @override
  String get multiviewUnavailableChannel => '频道不可用';

  @override
  String multiviewMoveUp(String channel) {
    return '上移 $channel';
  }

  @override
  String get multiviewNoneAvailable => '此多画面中的频道均不可用';

  @override
  String get multiviewManageTitle => '管理多画面';

  @override
  String get multiviewClearAll => '全部清除';

  @override
  String multiviewRemoveChannel(String channel) {
    return '移除 $channel';
  }

  @override
  String get close => '关闭';

  @override
  String get catchupBadgeAvailable => '可回看';

  @override
  String catchupBadgeAvailableDays(int days) {
    return '可回看 $days 天';
  }

  @override
  String get catchupProgramReplayable => '可回看重播';

  @override
  String get epgPreviousDay => '前一天';

  @override
  String get epgNow => '现在';

  @override
  String get epgNextDay => '后一天';

  @override
  String get epgChannels => '频道';

  @override
  String get epgNoData => '暂无 EPG 数据';

  @override
  String get epgProgramScheduledToRecord => '已计划录制';

  @override
  String get epgProgramCurrentlyRecording => '正在录制';

  @override
  String get epgToday => '今天';

  @override
  String get epgTomorrow => '明天';

  @override
  String get epgYesterday => '昨天';

  @override
  String get epgLiveBadge => '直播';

  @override
  String get epgReplayBadge => '回看';

  @override
  String get epgBadgeNew => '新';

  @override
  String get epgBadgePremiere => '首播';

  @override
  String get epgBadgeRepeat => '重播';

  @override
  String epgSeasonEpisode(int season, int episode) {
    return '第$season季 第$episode集';
  }

  @override
  String epgSeasonNumber(int season) {
    return '第$season季';
  }

  @override
  String epgEpisodeNumber(int episode) {
    return '第$episode集';
  }

  @override
  String epgDurationMinutes(int minutes) {
    return '$minutes分钟';
  }

  @override
  String epgDurationHours(int hours) {
    return '$hours小时';
  }

  @override
  String epgDurationHoursMinutes(int hours, int minutes) {
    return '$hours小时$minutes分钟';
  }

  @override
  String epgTimeLeft(String duration) {
    return '剩余$duration';
  }

  @override
  String epgStartsIn(String duration) {
    return '$duration后开始';
  }

  @override
  String get epgEnded => '已结束';

  @override
  String get epgWatchLive => '观看直播';

  @override
  String get epgPreview => '预览';

  @override
  String get epgWatchReplay => '观看回放';

  @override
  String get epgMoreOptions => '更多选项';

  @override
  String get epgKeyOk => '确定';

  @override
  String get epgKeyHoldOk => '长按确定';

  @override
  String epgSweepCompactLabel(int percent) {
    return '节目指南 $percent%';
  }

  @override
  String get epgSweepLoadingTitle => '正在加载节目指南';

  @override
  String epgSweepLoadingBody(int loaded, int total) {
    return '$total 个频道中已加载 $loaded 个';
  }

  @override
  String get playerGoBack => '返回';

  @override
  String get playerResumeWatching => '继续观看';

  @override
  String get playerContinue => '继续';

  @override
  String playerFromTime(String time) {
    return '从 $time 开始';
  }

  @override
  String get playerStartFromBeginning => '从头开始';

  @override
  String get playerWatchLive => '观看直播';

  @override
  String get dvrRecordingInProgress => '正在录制';

  @override
  String get dvrFinishing => '正在完成录制…';

  @override
  String get dvrStreamStopped => '此录制内容的播放已停止。';

  @override
  String get playerPlay => '播放';

  @override
  String get playerResume => '恢复播放';

  @override
  String get playerClearProgress => '清除进度';

  @override
  String get playerProgressCleared => '进度已清除';

  @override
  String get playerSkipPreviousTooltip => '上一个频道';

  @override
  String get playerSkipNextTooltip => '下一个频道';

  @override
  String get playerEpisodesTooltip => '剧集';

  @override
  String get playerEpisodePickerTitle => '剧集';

  @override
  String get playerNowPlayingMovie => '电影';

  @override
  String get playerNowPlayingSeries => '剧集';

  @override
  String playerNowPlayingSeasonEpisode(int season, int episode) {
    return '第$season季 · 第$episode集';
  }

  @override
  String get playerCommercialSkipped => '已跳过广告';

  @override
  String get playerSkipCommercial => '跳过广告';

  @override
  String get playerSkipCredits => '跳过片尾';

  @override
  String get playerSkipIntro => '跳过片头';

  @override
  String get playerUpNext => '即将播放';

  @override
  String playerEndsAt(String time) {
    return '$time 结束';
  }

  @override
  String get playerUpNextPlay => '播放下一集';

  @override
  String get playerUpNextDismiss => '关闭';

  @override
  String get playerLiveStreamEnded => '直播已结束';

  @override
  String get playerReturningToMenu => '正在返回菜单…';

  @override
  String get playerLoadingStream => '正在加载流…';

  @override
  String get searchHint => '搜索直播电视、电影和剧集…';

  @override
  String get searchSectionLiveTv => '直播电视';

  @override
  String get searchSectionMovies => '电影';

  @override
  String get searchSectionSeries => '剧集';

  @override
  String get searchSectionRecordings => '录制';

  @override
  String get vodSearchHint => '搜索…';

  @override
  String get seriesSearchHint => '搜索…';

  @override
  String get settingsTitle => '设置';

  @override
  String get settingsGeneral => '通用';

  @override
  String get settingsGeneralSubtitle => '语言、连接和账户';

  @override
  String get settingsIntegrations => '集成';

  @override
  String get settingsIntegrationsSubtitle => 'SIMKL、TheIntroDB 等';

  @override
  String get settingsAppearance => '外观';

  @override
  String get settingsAppearanceSubtitle => '布局、节目单和显示';

  @override
  String get settingsPlayback => '播放';

  @override
  String get settingsPlaybackSubtitle => '播放器、代理和 DVR';

  @override
  String get settingsReleaseNotesSubtitle => '本版本的更新内容';

  @override
  String get settingsSectionLanguageRegion => '语言和地区';

  @override
  String get settingsSectionLayout => '布局';

  @override
  String get settingsSectionDisplay => '显示';

  @override
  String get settingsSectionAndroidHomeScreen => 'Android TV 主屏幕';

  @override
  String get settingsAndroidHomeWatchNext => '继续观看';

  @override
  String get settingsAndroidHomeWatchNextHint =>
      '在主屏幕上以 M3U TV 行的形式显示继续观看（包括即将播放的剧集），同时显示在“接下来观看”行中，并带有进度条。';

  @override
  String get settingsAndroidHomeOnNow => '“正在播出”频道';

  @override
  String get settingsAndroidHomeOnNowHint =>
      '在主屏幕添加一行，按你的直播电视排序显示直播频道及其正在播出的节目。应用关闭时也会保持更新。';

  @override
  String get settingsAndroidHomeSports => '体育频道';

  @override
  String get settingsAndroidHomeSportsHint =>
      '在主屏幕添加一行，显示你的频道今天转播的比赛，与首页的体育行一致。';

  @override
  String get settingsSectionFilters => '筛选';

  @override
  String get settingsSectionStreaming => '流媒体';

  @override
  String get settingsSectionLiveTv => '直播电视';

  @override
  String get settingsSectionServices => '服务';

  @override
  String get settingsIntroDb => 'TheIntroDB';

  @override
  String get settingsIntroDbSubtitle => '使用社区时间戳显示跳过片头和跳过片尾提示';

  @override
  String get settingsLanguage => '语言';

  @override
  String get settingsLanguageSystem => '系统语言';

  @override
  String get settingsLangEnglish => '英语';

  @override
  String get settingsLangGerman => '德语';

  @override
  String get settingsLangSpanish => '西班牙语';

  @override
  String get settingsLangFrench => '法语';

  @override
  String get settingsLangChinese => '中文（简体）';

  @override
  String get settingsConnection => '连接';

  @override
  String get settingsStatusConnected => '已连接';

  @override
  String get settingsStatusUnavailable => '不可用';

  @override
  String get settingsStatusLabel => '状态';

  @override
  String get settingsSourceLabel => '来源';

  @override
  String get settingsServerTimezone => '服务器时区';

  @override
  String get settingsLastError => '最近错误';

  @override
  String get settingsRetryConnection => '重试连接';

  @override
  String get settingsEditServer => '编辑服务器设置';

  @override
  String get settingsActiveViewer => '当前用户';

  @override
  String get settingsClearCacheConfirm => '清除并刷新';

  @override
  String get settingsCacheCleared => '缓存已清除，内容正在后台刷新。';

  @override
  String get settingsClearCacheEpgHint => '重新加载期间仍显示当前节目指南';

  @override
  String get settingsClearCacheImagesHint => '海报和台标将在浏览时重新加载';

  @override
  String get settingsEpgCacheCleared => '节目指南正在后台刷新。';

  @override
  String get settingsImageCacheCleared => '图片缓存已清除。';

  @override
  String get settingsCacheSubtitle => '缓存内容即时加载，数据在后台自动刷新。';

  @override
  String get settingsStorage => '存储空间';

  @override
  String get settingsStorageSubtitle => '已保存的播放列表、节目指南和图片';

  @override
  String get settingsStorageTotal => '总计';

  @override
  String get settingsStorageGuide => '节目指南';

  @override
  String get settingsStorageArtwork => '图片';

  @override
  String get settingsStorageCalculating => '正在计算...';

  @override
  String get settingsStorageUnavailable => '不可用';

  @override
  String settingsStorageItems(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString 项';
  }

  @override
  String get settingsStorageNotStored => '未保存在此设备上';

  @override
  String get settingsStorageKeepPlaylists => '在此设备上保留的播放列表';

  @override
  String settingsStorageKeepPlaylistsValue(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '最近使用的 $count 个',
      one: '仅当前播放列表',
    );
    return '$_temp0';
  }

  @override
  String get settingsStorageClearPlaylistTitle => '清除已保存的内容？';

  @override
  String settingsStorageClearPlaylistBody(String name) {
    return '将从此设备移除 $name 的频道、电影、剧集和节目指南。下次切换到该播放列表时会重新下载。';
  }

  @override
  String settingsStorageClearActiveBody(String name) {
    return '将移除 $name 的频道、电影和剧集，并立即重新下载。';
  }

  @override
  String get settingsStorageClear => '清除';

  @override
  String get settingsStorageCleared => '已清除保存的内容。';

  @override
  String get settingsStorageGuideData => '节目指南数据';

  @override
  String settingsStorageProgrammes(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString 个节目';
  }

  @override
  String get settingsStorageClearGuideTitle => '刷新节目指南数据？';

  @override
  String get settingsStorageArtworkCache => '图片缓存';

  @override
  String get settingsStorageClearArtworkTitle => '清除图片？';

  @override
  String get settingsStorageClearAll => '全部清除';

  @override
  String get settingsStorageClearAllBody =>
      '将移除其他播放列表已保存的内容和所有图片。当前播放列表的频道、电影、剧集和节目指南会立即重新下载。';

  @override
  String get settingsEpgRefreshInterval => 'EPG 刷新间隔';

  @override
  String settingsEpgDurationMinutes(int count) {
    return '$count 分钟';
  }

  @override
  String get settingsEpgDurationHour => '1 小时';

  @override
  String settingsEpgDurationHours(int count) {
    return '$count 小时';
  }

  @override
  String get settingsManageViewers => '管理用户';

  @override
  String get settingsAddViewer => '添加新用户';

  @override
  String get settingsSwitchViewer => '切换用户';

  @override
  String get settingsViewerNameLabel => '用户名称';

  @override
  String get settingsCreate => '创建';

  @override
  String get settingsAccount => '账户';

  @override
  String get settingsProxyPlayback => '代理播放';

  @override
  String get settingsProxyPlaybackSubtitle =>
      '通过 m3u-editor 代理播放，并可为此设备选择转码配置。';

  @override
  String get settingsProxyUse => '使用代理';

  @override
  String get settingsProxyForced => '代理已在播放列表级别启用，无法关闭。';

  @override
  String get settingsProxyLiveProfile => '直播转码配置';

  @override
  String get settingsProxyVodProfile => '点播和剧集转码配置';

  @override
  String get settingsProxyProfileDefault => '默认';

  @override
  String get settingsProxyProfileDirect => '直连（不转码）';

  @override
  String get settingsProxyNoProfiles => '没有可用的转码配置——将使用直连代理播放。';

  @override
  String get settingsDvr => 'DVR';

  @override
  String get settingsDvrSubtitle => '录制内容播放设置。';

  @override
  String get settingsComskip => '广告跳过';

  @override
  String get settingsComskipSubtitle => '控制播放器在录制内容中检测到广告时的处理方式。';

  @override
  String get settingsComskipAutoSkip => '自动跳过广告';

  @override
  String get settingsParentalControls => '家长控制';

  @override
  String get settingsParentalControlsSubtitle => '用 PIN 码隐藏所选分类';

  @override
  String get settingsParentalControlsEnabled => '用 PIN 码锁定分类';

  @override
  String get settingsParentalControlsEnabledHint => '锁定的分类在整个应用中隐藏，直到输入 PIN 码。';

  @override
  String get settingsParentalControlsChangePin => '更改 PIN 码';

  @override
  String get settingsParentalControlsAutoLockAdult => '自动锁定成人分类';

  @override
  String get settingsParentalControlsAutoLockAdultHint =>
      '名称类似 18+、XXX 或 Adults 的分类，包括新增的分类';

  @override
  String get settingsParentalControlsShowLocked => '显示锁定内容';

  @override
  String get settingsParentalControlsShowLockedHint => '离开应用或 30 分钟未使用后会重新锁定';

  @override
  String get settingsParentalControlsLockedCategories => '锁定的分类';

  @override
  String settingsParentalControlsLockedCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已锁定 $countString 个',
      zero: '未锁定任何分类',
    );
    return '$_temp0';
  }

  @override
  String get settingsParentalControlsAutoLocked => '已自动锁定';

  @override
  String get settingsParentalControlsNoCategories => '此播放列表中没有分类';

  @override
  String get settingsParentalPinEnter => '输入 PIN 码';

  @override
  String get settingsParentalPinChoose => '设置 PIN 码';

  @override
  String get settingsParentalPinRepeat => '再次输入 PIN 码';

  @override
  String get settingsParentalPinHint => '4 到 8 位数字';

  @override
  String get settingsParentalPinWrong => 'PIN 码错误';

  @override
  String get settingsParentalPinMismatch => '两次输入的 PIN 码不一致';

  @override
  String get settingsParentalPinSubmit => '确定';

  @override
  String settingsParentalPinLockedOut(int minutes) {
    String _temp0 = intl.Intl.pluralLogic(
      minutes,
      locale: localeName,
      other: 'PIN 码错误次数过多，请在 $minutes 分钟后重试。',
    );
    return '$_temp0';
  }

  @override
  String get settingsDisconnectTitle => '断开连接？';

  @override
  String get settingsDisconnectBody => '您将被退出登录，需要重新输入凭据才能重新连接。';

  @override
  String get settingsDisconnectConfirm => '断开连接';

  @override
  String get settingsPlaylists => '播放列表';

  @override
  String get settingsPlaylistActive => '当前播放列表';

  @override
  String get settingsAddPlaylist => '添加播放列表';

  @override
  String get settingsSwitchPlaylist => '切换到此播放列表';

  @override
  String get settingsRenamePlaylist => '重命名播放列表';

  @override
  String get settingsRemovePlaylist => '移除播放列表';

  @override
  String get settingsRemovePlaylistTitle => '移除播放列表？';

  @override
  String settingsRemovePlaylistBody(String name) {
    return '$name 将从此设备中移除。您可以随时重新添加。';
  }

  @override
  String get settingsDisconnectBodyOtherPlaylists =>
      '您将退出此播放列表，并将其从此设备中移除。其他已保存的播放列表仍可用于重新连接。';

  @override
  String get settingsPlaylistNameLabel => '名称';

  @override
  String get settingsSave => '保存';

  @override
  String settingsSwitchPlaylistFailed(String error) {
    return '无法切换播放列表：$error';
  }

  @override
  String get settingsTabSaved => '已保存';

  @override
  String get settingsSavedPlaylistsTitle => '已保存的播放列表';

  @override
  String get settingsSavedPlaylistsSubtitle =>
      '重新连接此设备上保存的播放列表，或通过“配对”或“登录”添加新的播放列表。';

  @override
  String get settingsApp => '应用';

  @override
  String get settingsAppVersion => '版本';

  @override
  String get settingsAppUpdateStatus => '更新';

  @override
  String get settingsAppVersionChecking => '正在检查更新…';

  @override
  String get settingsAppUpToDate => '已是最新版本';

  @override
  String settingsAppUpdateAvailable(String version) {
    return '有可用更新：$version';
  }

  @override
  String get settingsAppUpdateNoticeTitle => '应用有可用更新';

  @override
  String settingsAppUpdateNoticeBody(String version) {
    return '版本 $version 已可安装。';
  }

  @override
  String get appUpdateTitle => '更新 M3U TV';

  @override
  String get appUpdateInstall => '安装更新';

  @override
  String appUpdateNoticeInstallBody(String version) {
    return '版本 $version 已就绪。选择以下载并安装。';
  }

  @override
  String get appUpdatePermissionMessage =>
      'M3U TV 需要安装应用的权限才能自我更新。请打开设置，允许 M3U TV 安装未知应用，然后返回此处。';

  @override
  String get appUpdateOpenSettings => '打开设置';

  @override
  String appUpdateDownloading(String version) {
    return '正在下载版本 $version...';
  }

  @override
  String appUpdateProgress(String received, String total) {
    return '$received / $total MB';
  }

  @override
  String appUpdateProgressUnknown(String received) {
    return '$received MB';
  }

  @override
  String get appUpdateConfirm =>
      '在 Android 提示时确认更新。安装期间 M3U TV 将关闭；完成后重新打开即可使用新版本。';

  @override
  String get appUpdateRetry => '重试';

  @override
  String get appUpdateDownloadFailed => '下载失败。请检查网络连接后重试。';

  @override
  String get appUpdateChecksumFailed => '下载内容与发布的校验和不符，已丢弃。请重试。';

  @override
  String get appUpdateCancelled => '更新已取消。';

  @override
  String get appUpdateConflict =>
      '此 M3U TV 是从其他来源（例如 Google Play）安装的，Android 无法直接更新。请先卸载，再从 GitHub 安装最新版本。';

  @override
  String get appUpdateStorage => '可用空间不足，无法安装更新。';

  @override
  String appUpdateInstallFailed(String reason) {
    return '无法安装更新：$reason';
  }

  @override
  String get settingsAppScanQr => '扫描以在手机上打开';

  @override
  String get settingsReleaseNotesTab => '最近更新';

  @override
  String get settingsReleaseNotesLoading => '正在加载版本说明…';

  @override
  String get settingsReleaseNotesError => '无法加载版本说明。请检查网络连接后重试。';

  @override
  String get settingsReleaseNotesRetry => '重试';

  @override
  String get settingsReleaseNotesCurrentBadge => '当前';

  @override
  String get settingsReleaseNotesNewBadge => '新';

  @override
  String settingsReleaseNotesYouAreOn(String version) {
    return '你的版本为 $version';
  }

  @override
  String settingsReleaseNotesNewerCount(int count) {
    return '$count 个更新版本';
  }

  @override
  String get settingsReleaseNotesUpToDate => '你使用的是最新版本';

  @override
  String get settingsReleaseNotesNoneForVersion => '此版本没有说明。';

  @override
  String get settingsReleaseNotesSelectVersion => '选择版本';

  @override
  String settingsReleaseNotesFeatureCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 项新功能',
    );
    return '$_temp0';
  }

  @override
  String settingsReleaseNotesFixCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 项修复',
    );
    return '$_temp0';
  }

  @override
  String get settingsReleaseNotesOlder => '较旧版本';

  @override
  String get settingsReleaseNotesNewer => '较新版本';

  @override
  String get settingsReleaseNotesHintVersions => '切换版本';

  @override
  String get settingsReleaseNotesHintScroll => '滚动';

  @override
  String get settingsFillAllFields => '请填写所有字段';

  @override
  String get settingsConnectionSettings => '连接设置';

  @override
  String get settingsConnectionSettingsSubtitle => '输入您的 Xtream Codes 信息';

  @override
  String get settingsConnectionSettingsHelp =>
      '请使用 m3u-editor 播放列表的 Xtream 连接信息，而不是 m3u-editor 网页登录账号。您需要服务器地址、Xtream 用户名和 Xtream 密码。';

  @override
  String get settingsServerUrl => '服务器地址';

  @override
  String get settingsServerUrlLocked => '使用本应用自带的服务器';

  @override
  String get settingsUsername => '用户名';

  @override
  String get settingsPassword => '密码';

  @override
  String get settingsConnect => '连接';

  @override
  String get settingsPairWithCode => '使用代码配对';

  @override
  String get settingsTabPair => '配对';

  @override
  String get settingsTabSignIn => '登录';

  @override
  String get settingsPairTabSubtitle => '输入您的服务器地址，然后使用代码配对此电视。';

  @override
  String get pairingEnterServerFirst => '请先输入您的服务器地址';

  @override
  String get pairingErrorGeneric => '配对失败或代码已过期，请重试。';

  @override
  String get pairingScanQr => '扫描以在手机上打开配对页面';

  @override
  String get pairingCopyCode => '复制代码';

  @override
  String get pairingCodeCopied => '已复制';

  @override
  String get pairingOpenBrowser => '在浏览器中打开';

  @override
  String get pairingPendingGoTo => '在您的手机或电脑上，访问：';

  @override
  String get pairingPendingEnterCode => '配对代码：';

  @override
  String get pairingPendingWaiting => '等待批准…';

  @override
  String get homeContinueWatching => '继续观看';

  @override
  String get homeNoContinueWatching => '暂无可继续观看的内容';

  @override
  String get homeViewAll => '查看全部';

  @override
  String homeContinueWatchingMoreCount(int count) {
    return '+$count 更多';
  }

  @override
  String get homeUpNext => '即将播放';

  @override
  String get homeScreenOnNowChannel => '正在播出';

  @override
  String homeScreenOnNowDescription(String channel, String start, String end) {
    return '$channel · $start - $end';
  }

  @override
  String get continueWatchingItemUnavailable => '该内容已不可用';

  @override
  String get homeNoLiveTv => '暂无直播电视';

  @override
  String get homeFavoriteChannels => '收藏频道';

  @override
  String get homeNoFavoriteChannels => '暂无收藏频道';

  @override
  String get homeNoMovies => '暂无电影';

  @override
  String get homeMovie => '电影';

  @override
  String get homeBrowseLiveTv => '浏览所有频道';

  @override
  String get homeBrowseSports => '你所关注联赛的全部比赛，含实时比分';

  @override
  String homeSportsStartsAt(String time) {
    return '$time 开始';
  }

  @override
  String homeSportsOnChannels(String channels) {
    return '在 $channels 播出';
  }

  @override
  String get homeBrowseMovies => '浏览所有电影';

  @override
  String get homeBrowseSeries => '浏览所有剧集';

  @override
  String homeBrowseCategory(String category) {
    return '$category 中的全部内容';
  }

  @override
  String get homeNothingToShow => '暂无内容';

  @override
  String get notificationsTitle => '通知';

  @override
  String get notificationsTabNotifications => '通知';

  @override
  String get notificationsTabChannelSettings => '频道设置';

  @override
  String get notificationsMarkAllRead => '全部标为已读';

  @override
  String get notificationsEmpty => '暂无通知';

  @override
  String get notificationsEmptyFiltered => '订阅频道暂无通知';

  @override
  String get notificationsChannelSubscriptions => '频道订阅';

  @override
  String get notificationsChannelSubtitle => '选择您希望接收的频道。全部不选则接收所有通知。';

  @override
  String get notificationsAllChannels => '全部频道';

  @override
  String get notificationsNoChannels => '暂无频道 — 收到通知后将在此显示。';

  @override
  String get notificationsJustNow => '刚刚';

  @override
  String notificationsMinutesAgo(int count) {
    return '$count分钟前';
  }

  @override
  String notificationsHoursAgo(int count) {
    return '$count小时前';
  }

  @override
  String notificationsDaysAgo(int count) {
    return '$count天前';
  }

  @override
  String notificationsReceivedAt(String time) {
    return '收到 $time';
  }

  @override
  String notificationsReadAt(String time) {
    return '已读 $time';
  }

  @override
  String get homeNoSeries => '暂无剧集';

  @override
  String get homeDvrRecordings => 'DVR 录制';

  @override
  String get homeDvrRecordingsBrowse => '浏览已完成和进行中的录制';

  @override
  String homeSeason(int number) {
    return '第$number季';
  }

  @override
  String get seriesSeasons => '剧集季';

  @override
  String get seriesCast => '演员阵容';

  @override
  String get relatedTitle => '相关内容';

  @override
  String seriesEpisodeCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 集',
      one: '1 集',
    );
    return '$_temp0';
  }

  @override
  String seriesPlayEpisode(int season, int episode) {
    return '播放 S${season}E$episode';
  }

  @override
  String seriesResumeEpisode(int season, int episode) {
    return '继续观看 S${season}E$episode';
  }

  @override
  String get seriesMarkWatched => '标记为已观看';

  @override
  String get seriesMarkUnwatched => '标记为未观看';

  @override
  String get seriesMarkedWatched => '已标记为已观看';

  @override
  String get seriesMarkedUnwatched => '已标记为未观看';

  @override
  String get seriesMarkSyncFailed => '无法同步观看状态';

  @override
  String seriesMarkSeasonPrompt(int number) {
    return '更新第 $number 季所有剧集的观看状态？';
  }

  @override
  String get traktWatchHistory => '观看历史';

  @override
  String get traktWatchHistorySubtitle => '将您的观看历史与 Trakt 同步，在各应用和服务间追踪进度。';

  @override
  String get traktNotConfigured => 'Trakt 客户端凭据未配置。';

  @override
  String get traktNotConfiguredHint =>
      '在 trakt.tv/oauth/applications 注册应用，并在构建时通过 --dart-define 设置 client ID 和 secret。';

  @override
  String get traktConnectPrompt => '连接您的 Trakt 账户，自动记录您的观看内容。';

  @override
  String get traktConnectButton => '连接 Trakt';

  @override
  String get traktScanQr => '扫描以在手机上打开';

  @override
  String get traktOpenBrowser => '在浏览器中打开';

  @override
  String get traktPendingGoTo => '在您的手机或电脑上，访问：';

  @override
  String get traktPendingEnterCode => '然后输入此代码：';

  @override
  String get traktPendingWaiting => '等待授权…';

  @override
  String get traktConnected => '已连接到 Trakt';

  @override
  String traktConnectedAs(String account) {
    return '已以 $account 身份连接到 Trakt';
  }

  @override
  String get traktDisconnectButton => '断开 Trakt';

  @override
  String get traktName => 'Trakt';

  @override
  String get simklName => 'Simkl';

  @override
  String serverWatchHistoryActive(String service) {
    return 'M3U Editor 会将此登录的观看进度发送到 $service。';
  }

  @override
  String serverWatchHistoryActiveAs(String service, String account) {
    return 'M3U Editor 会以 $account 的身份将此登录的观看进度发送到 $service。';
  }

  @override
  String serverWatchHistoryOverrideHint(String service) {
    return '在此连接即可在本设备上改用您自己的 $service 账户。';
  }

  @override
  String get serverWatchHistoryOverridden =>
      '本设备会将播放记录发送到此处连接的账户。断开连接即可改用服务器账户。';

  @override
  String get simklConnectPrompt => '连接你的 Simkl 账户，自动记录你观看的内容。';

  @override
  String get simklConnectButton => '连接 Simkl';

  @override
  String get simklConnected => '已连接到 Simkl';

  @override
  String simklConnectedAs(String account) {
    return '已以 $account 身份连接到 Simkl';
  }

  @override
  String get simklDisconnectButton => '断开 Simkl';

  @override
  String get simklNotConfigured => '未配置 Simkl 客户端 ID。';

  @override
  String get simklNotConfiguredHint =>
      '请在 simkl.com/settings/developer 注册应用，并通过 --dart-define=SIMKL_CLIENT_ID 设置客户端 ID。';

  @override
  String get mdblistName => 'MDBList';

  @override
  String get mdblistConnectPrompt => '连接你的 MDBList 账户，自动记录你观看的内容。';

  @override
  String get mdblistConnectButton => '连接 MDBList';

  @override
  String get mdblistConnected => '已连接到 MDBList';

  @override
  String mdblistConnectedAs(String account) {
    return '已以 $account 身份连接到 MDBList';
  }

  @override
  String get mdblistDisconnectButton => '断开 MDBList';

  @override
  String get mdblistNotConfigured => '未配置 MDBList 客户端 ID。';

  @override
  String get mdblistNotConfiguredHint =>
      '请在 mdblist.com/developer 注册应用，并通过 --dart-define=MDBLIST_CLIENT_ID 设置客户端 ID。';

  @override
  String get vodAllMovies => '全部电影';

  @override
  String get seriesAllSeries => '全部剧集';

  @override
  String homeConnectedSource(String label) {
    return '已连接来源：$label';
  }

  @override
  String get searchTypeToSearch => '输入以搜索';

  @override
  String get vodPlayMovie => '播放电影';

  @override
  String get vodContinueMovie => '继续播放';

  @override
  String get vodCast => '演员阵容';

  @override
  String get vodDirector => '导演';

  @override
  String get vodRecorded => '录制时间';

  @override
  String get detailDvrBadge => '录像';

  @override
  String get castShowAll => '查看全部演员';

  @override
  String vodTimeLeftMinutes(int minutes) {
    String _temp0 = intl.Intl.pluralLogic(
      minutes,
      locale: localeName,
      other: '还剩$minutes分钟',
    );
    return '$_temp0';
  }

  @override
  String vodTimeLeftHoursMinutes(int hours, int minutes) {
    return '还剩$hours小时$minutes分钟';
  }

  @override
  String get navAioStreams => 'AIOStreams';

  @override
  String get aiostreamsGetStreams => '获取播放源';

  @override
  String get aiostreamsLoadingStreams => '正在加载播放源…';

  @override
  String get aiostreamsNoStreams => '未找到播放源';

  @override
  String get aiostreamsSelectStream => '选择播放源';

  @override
  String get aiostreamsLoadMore => '加载更多';

  @override
  String get aiostreamsSearchHint => '搜索电影和剧集…';

  @override
  String get aiostrreamsCatalogEmpty => '暂无内容';

  @override
  String get aiostreamsToggleFavorite => '收藏';

  @override
  String get aiostreamsMyFavorites => '我的收藏';

  @override
  String get aiostreamsContinueWatching => '继续观看';

  @override
  String get aiostreamsSearch => '搜索 AIOStreams';

  @override
  String get aiostreamsSearchResults => '搜索结果';

  @override
  String get aiostreamsNoResults => '未找到结果';

  @override
  String get aiostreamsSearchAll => '全部';

  @override
  String get requestsTitle => '请求';

  @override
  String get requestsTabSearch => '搜索';

  @override
  String get requestsTabMyRequests => '我的请求';

  @override
  String get requestsSearchHint => '搜索…';

  @override
  String get requestsNoResults => '未找到结果';

  @override
  String get requestsAlreadyAvailable => '已可观看';

  @override
  String get requestsAlreadyRequested => '已请求';

  @override
  String get requestsRequestButton => '请求';

  @override
  String get requestsSeasonsHeading => '季';

  @override
  String get requestsSeasonSpecials => '特别篇';

  @override
  String get requestsSelectAllSeasons => '全选';

  @override
  String get requestsClearSeasons => '清除';

  @override
  String requestsSubmitted(String title) {
    return '已请求“$title”';
  }

  @override
  String requestsSubmittedPendingApproval(String title) {
    return '“$title”已提交等待批准';
  }

  @override
  String requestsSubmitFailed(String title, String error) {
    return '无法请求“$title”：$error';
  }

  @override
  String get requestsMyRequestsEmpty => '您还没有请求过任何内容';

  @override
  String get requestsDismiss => '移除';

  @override
  String requestsDismissFailed(String error) {
    return '无法移除请求：$error';
  }

  @override
  String get requestsStatusPendingApproval => '待批准';

  @override
  String get requestsStatusApproved => '已批准';

  @override
  String get requestsStatusRejected => '已拒绝';

  @override
  String get requestsStatusCompleted => '已完成';

  @override
  String get requestsStatusUnknown => '未知';

  @override
  String get dvrRecordingsTitle => '录制';

  @override
  String get dvrRecordingsSubtitle => '已完成的录制和正在录制的节目';

  @override
  String get dvrNoRecordings => '没有可用的 DVR 录制';

  @override
  String get dvrNotConfigured => '请在设置中连接到您的服务';

  @override
  String get dvrCancel => '取消';

  @override
  String get dvrDelete => '删除';

  @override
  String dvrStopTitle(String title) {
    return '停止录制 — $title';
  }

  @override
  String get dvrStopMessage => '保留在录制列表中，还是立即删除？';

  @override
  String get dvrStopKeep => '保留录制';

  @override
  String get dvrStopDelete => '删除录制';

  @override
  String get dvrStopBack => '返回';

  @override
  String get dvrCancelSuccess => '录制已取消';

  @override
  String get dvrCancelFailed => '无法取消录制';

  @override
  String get dvrDeleteTitle => '删除录制？';

  @override
  String get dvrDeleteMessage => '此录制将被永久删除。';

  @override
  String get dvrDeleteDismiss => '保留';

  @override
  String get dvrDeleteConfirm => '删除录制';

  @override
  String get dvrDeleteSuccess => '录制已删除';

  @override
  String get dvrDeleteFailed => '无法删除录制';

  @override
  String get liveTvStopRecording => '停止录制';

  @override
  String get playerEnterFullscreen => '全屏';

  @override
  String get playerExitFullscreen => '退出全屏';

  @override
  String get playerMinimize => '最小化';

  @override
  String get playerExpand => '放大';

  @override
  String get playerSeekUnavailableTranscoding => '转码时无法跳转进度';

  @override
  String get playerRecordNowTooltip => '录制当前节目';

  @override
  String get playerStopRecordingTooltip => '停止录制';

  @override
  String get dvrMoreActions => '更多操作';

  @override
  String get dvrPlay => '播放';

  @override
  String get dvrSelect => '选择';

  @override
  String get dvrStop => '停止';

  @override
  String get dvrStatusRecording => '正在录制';

  @override
  String get dvrStatusScheduled => '已计划';

  @override
  String get dvrStatusFailed => '失败';

  @override
  String get dvrExitSelection => '退出选择';

  @override
  String dvrSelectedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已选择 $count 项',
      zero: '未选择任何项目',
    );
    return '$_temp0';
  }

  @override
  String get dvrStorageTitle => 'DVR 存储';

  @override
  String get dvrStorageUnlimited => '无限';

  @override
  String dvrStorageUsedUnlimited(String used) {
    return '已使用 $used';
  }

  @override
  String dvrStorageUsedWithQuota(String used, String quota) {
    return '已使用 $used，共 $quota';
  }

  @override
  String dvrStorageRecordingCount(int count) {
    return '$count 个录制';
  }

  @override
  String get dvrSeriesChannel => '频道';

  @override
  String get dvrSeriesStartEarly => '提前开始';

  @override
  String get dvrSeriesUseDefault => '使用默认';

  @override
  String dvrEpisodeCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 集',
      one: '1 集',
    );
    return '$_temp0';
  }

  @override
  String get dvrDeleteSeriesRule => '删除规则';

  @override
  String get dvrEditSeriesRule => '编辑规则';

  @override
  String get dvrUpdateSeriesRuleFailed => '无法更新剧集规则';

  @override
  String get dvrSeriesSave => '保存';

  @override
  String get dvrSeriesSecondsSuffix => '秒';

  @override
  String get dvrSeriesMode => '剧集模式';

  @override
  String get dvrUpdateSeriesRuleSuccess => '剧集规则已更新';

  @override
  String get dvrSeriesModeAll => '全部剧集';

  @override
  String get dvrSeriesMatchModeStartsWith => '开头匹配';

  @override
  String get dvrDeleteSeriesRuleConfirm => '确定删除此剧集规则？';

  @override
  String get dvrSeriesCancel => '取消';

  @override
  String get dvrDeleteSeriesRuleSuccess => '剧集规则已删除';

  @override
  String get dvrSeriesRulesTitle => '规则';

  @override
  String get dvrSeriesMatchModeContains => '包含';

  @override
  String get dvrSeriesMatchModeExact => '精确';

  @override
  String get dvrSeriesModeUseDefault => '使用默认';

  @override
  String get dvrSeriesModeNewFlag => '仅新增';

  @override
  String get dvrDeleteSeriesRuleFailed => '无法删除剧集规则';

  @override
  String get dvrSeriesKeepLast => '保留最后';

  @override
  String get dvrSeriesModeUniqueSe => '唯一S-E';

  @override
  String get dvrSeriesAnyChannel => '任意频道';

  @override
  String get dvrSeriesMatchMode => '匹配模式';

  @override
  String get dvrSeriesEndLate => '延迟结束';

  @override
  String get dvrSeriesOptions => '选项';

  @override
  String dvrSeriesOptionsFor(String title) {
    return '选项：$title';
  }

  @override
  String get dvrSeriesAllEpisodesWarning =>
      '在任意频道录制全部剧集可能会产生重复——请使用仅新增或唯一S-E去重。';

  @override
  String get dvrSeriesRulesEmpty => '暂无剧集规则';

  @override
  String get dvrSeriesPriority => '优先级';

  @override
  String get epgRecordSeries => '录制整部剧集';

  @override
  String epgRecordSeriesSuccess(String title) {
    return '已为 $title 设置整剧录制';
  }

  @override
  String get epgRecordSeriesFailed => '无法设置整剧录制';

  @override
  String get epgRecordSeriesDuplicate => '整剧录制已设置';

  @override
  String get navShows => '剧集';

  @override
  String get showAiringNext => '下次播出';

  @override
  String get showAiringNone => 'EPG 中暂无即将播出的剧集';

  @override
  String showChannelCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个频道',
      one: '1 个频道',
    );
    return '$_temp0';
  }

  @override
  String get showDeleteRule => '删除剧集规则';

  @override
  String showDeleteRuleConfirm(String title) {
    return '删除 $title 的剧集规则？未来剧集将不会被录制。已完成的录制不会被删除。';
  }

  @override
  String get showSeriesRuleActive => '剧集规则已启用';

  @override
  String get showScheduled => '已计划';

  @override
  String showBatchRecord(int count) {
    return '录制 ($count)';
  }

  @override
  String showBatchScheduleSummary(int scheduled, int failed) {
    String _temp0 = intl.Intl.pluralLogic(
      failed,
      locale: localeName,
      other: '失败 $failed 个。',
      one: '失败 1 个。',
      zero: '全部成功。',
    );
    return '已安排 $scheduled 个录制。$_temp0';
  }

  @override
  String showBatchScheduleFailures(String titles) {
    return '失败: $titles';
  }

  @override
  String get showDetailTitle => '节目详情';

  @override
  String showEpisodesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 集',
      one: '1 集',
    );
    return '$_temp0';
  }

  @override
  String get showRecordSeries => '录制整部剧集';

  @override
  String showRecordSeriesConfirm(String title, String channel) {
    return '在 $channel 录制 $title 的每一集？';
  }

  @override
  String showRecordSeriesFailed(String title) {
    return '无法为 $title 设置整剧录制';
  }

  @override
  String showRecordSeriesSuccess(String title) {
    return '已为 $title 设置整剧录制';
  }

  @override
  String showRecordSeriesDuplicate(String title) {
    return '已为 $title 设置过整剧录制';
  }

  @override
  String get showsError => '无法搜索剧集';

  @override
  String get showsNoResults => '未找到匹配的剧集';

  @override
  String get showsSearchError => '搜索失败';

  @override
  String get showsSearchHint => '按标题搜索剧集';

  @override
  String get showsTitle => '剧集';

  @override
  String showNotFound(String title) {
    return '未找到剧集“$title”';
  }

  @override
  String get settingsView => '视图';

  @override
  String get mediaBrowseTab => '浏览';

  @override
  String get settingsMediaBrowseLayout => '电影和剧集布局';

  @override
  String get settingsMediaBrowseLayoutList => '分类列表';

  @override
  String get settingsMediaBrowseLayoutRows => '分类行';

  @override
  String get settingsPosterSize => '海报大小';

  @override
  String get settingsPosterSizeLarge => '大';

  @override
  String get settingsPosterSizeNormal => '标准';

  @override
  String get settingsPosterSizeCompact => '紧凑';

  @override
  String get settingsLiveTvLayout => '直播电视布局';

  @override
  String get settingsLiveTvLayoutList => '列表';

  @override
  String get settingsLiveTvLayoutGrid => '网格';

  @override
  String get settingsLiveTvLayoutTimeline => '时间线';

  @override
  String get settingsLiveTvChannelColumn => '频道列显示';

  @override
  String get settingsLiveTvChannelColumnLogoTitle => '台标+名称';

  @override
  String get settingsLiveTvChannelColumnLogoOnly => '仅台标';

  @override
  String get settingsLiveTvChannelColumnTitleOnly => '仅名称';

  @override
  String get settingsEpgStartView => '节目单起始时间';

  @override
  String get settingsEpgStartViewCurrentTime => '当前时间';

  @override
  String get settingsEpgStartViewPrimeTime => '黄金时段';

  @override
  String get settingsEpgPreviewPlayback => '节目指南预览播放';

  @override
  String get settingsEpgPreviewPlaybackOff => '关闭';

  @override
  String get settingsEpgPreviewPlaybackPauseToPlay => '停留后播放';

  @override
  String get settingsEpgPreviewPlaybackClickToPreview => '按 OK 键预览';

  @override
  String get settingsGuideSyncIndicator => '节目指南同步进度';

  @override
  String get settingsGuideSyncIndicatorFull => '完整通知';

  @override
  String get settingsGuideSyncIndicatorCompact => '紧凑';

  @override
  String get settingsGuideSyncIndicatorOff => '关闭';

  @override
  String get settingsEpgPreviewDelay => '预览延迟';

  @override
  String settingsEpgPreviewDelaySeconds(int count) {
    return '$count 秒';
  }

  @override
  String get settingsFilterPersistence => '筛选保留';

  @override
  String get settingsFilterPersistenceRemember => '记住';

  @override
  String get settingsFilterPersistenceReset => '每次重置';

  @override
  String get vodSortDialogTitle => '电影排序';

  @override
  String get seriesSortDialogTitle => '剧集排序';

  @override
  String get mediaSortDefault => '默认';

  @override
  String get mediaSortRating => '评分';

  @override
  String get mediaSortReleaseDateNewest => '最新优先';

  @override
  String get mediaSortReleaseDateOldest => '最早优先';

  @override
  String get mediaSortTitleAsc => '标题 (A-Z)';

  @override
  String get mediaSortTitleDesc => '标题 (Z-A)';

  @override
  String get mediaSortFavoritesFirst => '收藏优先';

  @override
  String get liveTvSortDialogTitle => '频道排序方式';

  @override
  String get channelSortPlaylistOrder => '播放列表顺序';

  @override
  String get channelSortChannelNumber => '频道编号';

  @override
  String get channelSortAlphabeticalAsc => '字母顺序 (A-Z)';

  @override
  String get channelSortAlphabeticalDesc => '字母顺序 (Z-A)';

  @override
  String get settingsDefaultStartPage => '默认启动页面';

  @override
  String get settingsHomeScreenStyle => '主屏幕';

  @override
  String get settingsHomeScreenStyleSimplified => '简洁';

  @override
  String get settingsHomeScreenStyleRich => '聚光灯';

  @override
  String get settingsMobileHomeSpotlight => '首页聚光灯';

  @override
  String get settingsMobileHomeSpotlightSubtitle => '在首页顶部滑动浏览精选内容';

  @override
  String get settingsSectionPlayer => '播放器';

  @override
  String get settingsVodPlayer => '电影和剧集播放器';

  @override
  String get settingsVodPlayerExoPlayerFirst => '优先尝试 ExoPlayer';

  @override
  String get settingsVodPlayerMpv => '使用 mpv';

  @override
  String get settingsHdrMode => 'HDR 模式';

  @override
  String get settingsHdrModeHint =>
      '允许 HDR 视频将显示器切换到 HDR 模式。仅限 Windows 和 Linux。';

  @override
  String get settingsMatchRefreshRate => '匹配显示器刷新率';

  @override
  String get settingsMatchRefreshRateHint => '播放开始时将显示器切换为视频的帧率。屏幕可能会短暂闪烁或黑屏。';

  @override
  String get settingsDeinterlace => '视频去隔行';

  @override
  String get settingsDeinterlaceHint =>
      '消除隔行扫描频道（如 1080i 和 576i）的梳状条纹。会占用更多 CPU。';

  @override
  String get settingsSurroundSound => '环绕声（HDMI 5.1）';

  @override
  String get settingsSurroundSoundHint =>
      '向通过 HDMI 连接的环绕声功放输出最多 5.1 声道。从下一次播放开始生效。';

  @override
  String get settingsAudioPassthrough => 'Dolby Digital 和 DTS 直通';

  @override
  String get settingsAudioPassthroughHint =>
      '将 Dolby Digital 和 DTS 不经解码直接发送到功放。此时由功放控制音量，其他格式仍以 PCM 播放。如果没有声音，请关闭此选项。';

  @override
  String get settingsHideOverlayOnStart => '开始播放时隐藏播放器叠加层';

  @override
  String get settingsHideOverlayOnStartHint =>
      '播放开始时只显示画面，不显示控制栏和频道信息。按任意按键或轻触屏幕即可显示。';

  @override
  String get settingsBackMinimizesPlayer => '返回键最小化播放器';

  @override
  String get settingsBackMinimizesPlayerHint =>
      '按返回键时将播放缩小为悬浮窗口，可继续浏览，而不是停止播放。关闭悬浮窗口即可停止播放。';

  @override
  String get settingsLiveUpDownKeys => '直播电视中的上下键';

  @override
  String get settingsLiveUpDownKeysShowControls => '显示控制栏';

  @override
  String get settingsLiveUpDownKeysChangeChannel => '切换频道（向上为下一个）';

  @override
  String get settingsLiveUpDownKeysChangeChannelReversed => '切换频道（向下为下一个）';

  @override
  String get settingsBackgroundAudio => '后台音频';

  @override
  String get settingsBackgroundAudioHint => '离开应用或锁定屏幕时继续播放音频，并在锁屏和通知中显示播放控制。';

  @override
  String get settingsPrebufferLive => '播放前缓冲直播流';

  @override
  String get settingsPrebufferLiveHint =>
      '频道开始播放前先缓冲几秒视频，让到达不稳定的直播流不再频繁暂停缓冲。切换频道会多花几秒。';

  @override
  String get settingsNavigationSound => '导航音效';

  @override
  String get settingsNavigationSoundHint => '使用遥控器或键盘移动焦点时播放点击音效。';

  @override
  String get settingsToggleOn => '开';

  @override
  String get settingsToggleOff => '关';

  @override
  String get settingsOptimizeFor => '优化目标';

  @override
  String get settingsOptimizeForQuality => '画质';

  @override
  String get settingsOptimizeForQualityHint => '图像更清晰，内存占用更高。';

  @override
  String get settingsOptimizeForSpeed => '速度';

  @override
  String get settingsOptimizeForSpeedHint => '加载更快，图像质量降低。';

  @override
  String get settingsFontSize => '显示大小';

  @override
  String get settingsFontSizeVerySmall => '特小';

  @override
  String get settingsFontSizeSmall => '小';

  @override
  String get settingsFontSizeNormal => '标准';

  @override
  String get settingsFontSizeLarge => '大';

  @override
  String get settingsFontSizeVeryLarge => '特大';

  @override
  String get settingsColorTheme => '颜色主题';

  @override
  String get settingsColorThemePreview => '预览';

  @override
  String get settingsColorThemePresets => '预设';

  @override
  String get settingsColorThemeTv => 'M3U TV';

  @override
  String get settingsColorThemeEditor => 'M3U Editor';

  @override
  String get settingsColorThemeProxy => 'M3U Proxy';

  @override
  String get settingsColorThemeOled => 'OLED 纯黑';

  @override
  String get settingsColorThemeDracula => '德古拉';

  @override
  String get settingsColorThemeCyberpunk => '赛博朋克';

  @override
  String get settingsColorPrimary => '主色';

  @override
  String get settingsColorIcons => '图标';

  @override
  String get settingsColorSecondary => '辅助色';

  @override
  String get settingsColorSelected => '选中';

  @override
  String get settingsColorSurface => '表面';

  @override
  String get settingsColorCard => '卡片';

  @override
  String get personDetailsFilmography => '作品年表';

  @override
  String get personDetailsBioUnavailable => '暂无简介。';

  @override
  String get personDetailsEmpty => '暂无作品年表。';

  @override
  String get personDetailsError => '无法加载该演员的作品年表。';

  @override
  String get personDetailsFilterInLibrary => '库中已有';

  @override
  String get personDetailsNoLibraryMatches => '该演员的作品年表中没有你库中已有的内容。';

  @override
  String get settingsLogsDiagnostics => '日志与诊断';

  @override
  String get settingsLogsDiagnosticsSubtitle => '设备详情和本次会话的日志，用于排查问题';

  @override
  String get settingsPlaybackDiagnostics => '显示播放诊断信息';

  @override
  String get settingsPlaybackDiagnosticsHint => '在播放器控件中显示当前播放器及其切换原因，用于排查问题。';

  @override
  String get diagnosticsUpload => '上传到服务器';

  @override
  String get diagnosticsRefresh => '刷新';

  @override
  String get diagnosticsClear => '清除日志';

  @override
  String get diagnosticsUploading => '正在上传日志...';

  @override
  String diagnosticsUploaded(int id) {
    return '日志已上传（#$id）。管理员可在 m3u-editor 的 设备 > 已注册设备 中查看。';
  }

  @override
  String diagnosticsUploadFailed(String error) {
    return '无法上传日志：$error';
  }

  @override
  String get diagnosticsNotConnected => '请先连接服务器再上传日志。';

  @override
  String get diagnosticsDeviceHeading => '设备';

  @override
  String diagnosticsLogsHeading(int count) {
    return '日志（$count）';
  }

  @override
  String get diagnosticsNoLogs => '本次会话尚无日志。';

  @override
  String get trailerButton => '预告片';

  @override
  String trailerSeasonButton(int season) {
    return '第 $season 季预告片';
  }

  @override
  String get trailerWatch => '观看预告片';

  @override
  String get mediaSortRecentlyAdded => '最近添加';

  @override
  String get mediaSortRecentlyUpdated => '最近更新';

  @override
  String get playerTrackAudio => '音频';

  @override
  String get playerTrackSubtitles => '字幕';

  @override
  String get playerTrackAudioTitle => '音轨';

  @override
  String get playerTrackSubtitleTitle => '字幕轨道';

  @override
  String get playerTrackAudioDisabled => '禁用';

  @override
  String get playerTrackSubtitlesOff => '关闭';

  @override
  String get playerOnlineSubtitlesSearch => '在线搜索';

  @override
  String get playerOnlineSubtitlesTitle => '在线字幕';

  @override
  String get playerOnlineSubtitlesSearching => '正在搜索字幕…';

  @override
  String get playerOnlineSubtitlesLoading => '正在加载字幕…';

  @override
  String get playerOnlineSubtitlesEmpty => '未找到此内容的字幕。';

  @override
  String get playerOnlineSubtitlesFailed => '无法加载字幕。请检查网络连接后重试。';

  @override
  String get playerOnlineSubtitlesRetry => '重试';

  @override
  String get playerOnlineSubtitlesAllLanguages => '所有语言';

  @override
  String get settingsOnlineSubtitles => '在线字幕';

  @override
  String get settingsOnlineSubtitlesSubtitle => '在播放器的字幕菜单中查找电影和剧集的字幕。';

  @override
  String get settingsOnlineSubtitlesAddress => '字幕来源';

  @override
  String get settingsOnlineSubtitlesAddressHint => 'Stremio 字幕插件地址';

  @override
  String get settingsOnlineSubtitlesAddressInvalid => '请输入有效的 http 或 https 地址。';

  @override
  String get settingsOnlineSubtitlesUseDefault => '使用默认值';

  @override
  String get playerHdrOn => 'HDR 开';

  @override
  String get playerHdrOff => 'HDR 关';

  @override
  String get playerStartOver => '从头开始';

  @override
  String get playerDiagBackend => '后端';

  @override
  String get playerDiagFallback => '回退';

  @override
  String get playerDiagCodec => '编解码器';

  @override
  String get playerDiagTranscode => '转码';

  @override
  String get playerDiagCleanup => '清理';

  @override
  String get metaWriter => '编剧';

  @override
  String get mediaClearSearch => '清除搜索';

  @override
  String seriesEpisodesLoadFailed(String error) {
    return '无法加载剧集：$error';
  }

  @override
  String get seriesNoEpisodes => '暂无剧集';

  @override
  String get settingsConnecting => '正在连接...';

  @override
  String get favoritesNoChannels => '没有收藏的频道';

  @override
  String get favoritesNoMovies => '没有收藏的电影';

  @override
  String get favoritesNoSeries => '没有收藏的剧集';

  @override
  String get seriesLoadFailed => '无法加载剧集';

  @override
  String get vodLoadFailed => '无法加载电影';

  @override
  String get vodNoSynopsis => '暂无简介。';

  @override
  String get settingsConnectionFailed => '连接失败。请检查您的凭据。';

  @override
  String get settingsConnectingSubtitle => '正在连接到您的服务，请稍候';

  @override
  String get settingsCreateViewerFailed => '无法创建观看者。请重试。';

  @override
  String get searchNoResults => '未找到结果';

  @override
  String get playerLoadTimedOut => '流加载超时。服务器可能无法访问，或流地址无效。';

  @override
  String get playerErrorTitle => '播放错误';

  @override
  String get navSports => '体育';

  @override
  String get sportsScopeAll => '全部联赛';

  @override
  String get sportsScopeMyTeams => '我的球队';

  @override
  String get sportsSearchHint => '搜索球队';

  @override
  String get sportsLeaguesButton => '联赛';

  @override
  String get sportsLeaguesTitle => '显示联赛';

  @override
  String sportsLeaguesShownCount(int shown, int total) {
    return '显示 $shown/$total';
  }

  @override
  String get sportsDone => '完成';

  @override
  String get sportsLiveNow => '正在直播';

  @override
  String get sportsLiveBadge => '直播';

  @override
  String get sportsFinal => '已结束';

  @override
  String get sportsPostponed => '已延期';

  @override
  String get sportsNoGames => '这一天没有比赛';

  @override
  String get sportsNoLeagues => '未选择联赛。请在“联赛”中选择。';

  @override
  String get sportsMyTeamsEmpty => '你还没有关注任何球队。使用“球队”来选择，或长按一场比赛。';

  @override
  String get sportsMyTeamsNoGames => '你关注的球队这一天没有比赛';

  @override
  String sportsChannelCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个频道',
    );
    return '$_temp0';
  }

  @override
  String playerSportsScore(
    String firstTeam,
    String firstScore,
    String secondScore,
    String secondTeam,
  ) {
    return '$firstTeam $firstScore - $secondScore $secondTeam';
  }

  @override
  String get sportsNoChannel => '无频道';

  @override
  String get sportsEventChannel => '赛事频道';

  @override
  String get sportsWatch => '观看';

  @override
  String get sportsViewDetails => '比赛详情';

  @override
  String get sportsDetailsTitle => '比赛';

  @override
  String get sportsFollow => '关注';

  @override
  String get sportsFollowing => '已关注';

  @override
  String get sportsDetailsOnYourChannels => '你的频道';

  @override
  String get sportsDetailsLoadFailed => '无法加载比赛详情。稍后将重试。';

  @override
  String get sportsDetailsUnavailable => '这场比赛暂无更多详情。';

  @override
  String get sportsDetailsLineScore => '各节比分';

  @override
  String get sportsDetailsTotalShort => '总';

  @override
  String get sportsDetailsEvents => '关键时刻';

  @override
  String get sportsDetailsStats => '球队数据';

  @override
  String get sportsDetailsSeasonStats => '赛季数据';

  @override
  String get sportsDetailsLeaders => '最佳球员';

  @override
  String get sportsDetailsSeasonLeaders => '赛季领先球员';

  @override
  String get sportsDetailsInfo => '比赛信息';

  @override
  String get sportsDetailsStart => '开始时间';

  @override
  String get sportsDetailsVenue => '场地';

  @override
  String get sportsDetailsAttendance => '观众人数';

  @override
  String get sportsDetailsOfficials => '裁判';

  @override
  String get sportsDetailsSeries => '系列赛';

  @override
  String get sportsDetailsBroadcast => '转播';

  @override
  String sportsFollowTeam(String team) {
    return '关注 $team';
  }

  @override
  String sportsUnfollowTeam(String team) {
    return '取消关注 $team';
  }

  @override
  String sportsFollowingTeam(String team) {
    return '已关注 $team';
  }

  @override
  String sportsUnfollowedTeam(String team) {
    return '已取消关注 $team';
  }

  @override
  String sportsAddedToMultiview(String channel) {
    return '已将 $channel 添加到多画面';
  }

  @override
  String sportsFixtureAt(String away, String home) {
    return '$away 客场对阵 $home';
  }

  @override
  String sportsFixtureVs(String home, String away) {
    return '$home 对阵 $away';
  }

  @override
  String get sportsUnavailable =>
      '此服务器未开启体育功能。管理员可以在 M3U Editor 的 设置 > 集成 > 体育 中启用。';

  @override
  String get sportsLoadFailed => '无法加载比赛，稍后将重试。';

  @override
  String get sportsTeamsButton => '球队';

  @override
  String get sportsTeamsTitle => '选择你的球队';

  @override
  String get sportsTeamsLoadFailed => '无法加载球队。请重新选择该联赛以重试。';

  @override
  String get sportsNoTeams => '未找到球队';

  @override
  String get homeAioStreamsBrowse => '浏览你的 AIOStreams 目录';

  @override
  String get homeRequestsBrowse => '搜索并请求电影和剧集';

  @override
  String get settingsNavLayout => '导航和主页';

  @override
  String get settingsNavLayoutSubtitle => '重新排序或隐藏导航和主页中的栏目';

  @override
  String get settingsManagedByServer => '由你的服务器管理。请联系管理员更改。';

  @override
  String get settingsNavLayoutHintRemote =>
      '在某一行按确定键将其选中,用上下键移动,再按确定键放下。按返回键取消。';

  @override
  String get settingsNavLayoutHintTouch => '拖动行的手柄即可移动。';

  @override
  String get settingsNavLayoutPinned => '主页和搜索固定在顶部,通知和设置固定在底部,继续观看始终位于主页首位。';

  @override
  String get settingsNavLayoutColumnNav => '导航';

  @override
  String get settingsNavLayoutReset => '恢复默认';

  @override
  String get settingsNavLayoutResetMessage => '这将恢复这些栏目的原始顺序和显示状态。';

  @override
  String get settingsNavLayoutResetConfirm => '恢复';

  @override
  String get dvrStatusProcessing => '处理中';

  @override
  String get dvrStatusCompleted => '已完成';

  @override
  String get dvrStatusCancelled => '已取消';

  @override
  String get dvrFilterAll => '全部';

  @override
  String dvrFilterWithCount(String label, int count) {
    return '$label（$count）';
  }

  @override
  String get dvrFilterEmpty => '没有符合此筛选条件的录像';

  @override
  String dvrSortButton(String option) {
    return '排序：$option';
  }

  @override
  String get dvrSortDialogTitle => '录像排序';

  @override
  String get dvrSortNewest => '最新优先';

  @override
  String get dvrSortOldest => '最早优先';

  @override
  String get dvrSortTitle => '标题（A-Z）';

  @override
  String get dvrLoadError => '无法加载你的录像，服务器返回了错误。';

  @override
  String get dvrLoadOffline => '无法连接到你的服务器。请检查网络连接后重试。';

  @override
  String get dvrLoadPartial => '部分较早的录像未能加载。';

  @override
  String get dvrLoadRefreshFailed => '无法刷新你的录像，当前显示的是上次加载的列表。';

  @override
  String get dvrRetry => '重试';

  @override
  String get requestsProviderHeading => '请求来源';

  @override
  String get playerAudioSync => '音频同步';

  @override
  String get playerSubtitleSync => '字幕同步';

  @override
  String playerSyncRow(String label, String value) {
    return '$label：$value';
  }

  @override
  String playerSyncMilliseconds(String value) {
    return '$value 毫秒';
  }

  @override
  String playerSyncSeconds(String value) {
    return '$value 秒';
  }

  @override
  String get playerSyncReset => '重置';

  @override
  String get playerSyncDone => '完成';

  @override
  String get playerAudioSyncHint => '加号延后音频，减号提前音频。会为此频道或节目保存。';

  @override
  String get playerSubtitleSyncHint => '加号延后字幕，减号提前字幕。会为此频道或节目保存。';

  @override
  String get carPlayFavorites => '收藏';

  @override
  String get carPlayNoFavorites => '还没有收藏的频道';

  @override
  String get carPlayNoFavoritesHint => '在 iPhone 上的 M3U TV 中收藏频道，即可在此处查看。';

  @override
  String get carPlaySignInHint => '在 iPhone 上打开 M3U TV 进行登录。';

  @override
  String get homeSpotlightMoreInfo => '更多信息';

  @override
  String get subtitleStyleTitle => '字幕样式';

  @override
  String get settingsSubtitleStyleSubtitle => '大小、颜色、边缘、背景和位置';

  @override
  String get subtitleStyleSize => '大小';

  @override
  String get subtitleStyleTextColor => '文字颜色';

  @override
  String get subtitleStyleTextOpacity => '文字不透明度';

  @override
  String get subtitleStyleWeight => '字重';

  @override
  String get subtitleStyleWeightRegular => '常规';

  @override
  String get subtitleStyleWeightBold => '粗体';

  @override
  String get subtitleStyleEdge => '边缘';

  @override
  String get subtitleStyleEdgeOutline => '描边';

  @override
  String get subtitleStyleEdgeShadow => '投影';

  @override
  String get subtitleStyleEdgeNone => '无';

  @override
  String get subtitleStyleBackground => '背景';

  @override
  String get subtitleStyleBackgroundOff => '关闭';

  @override
  String get subtitleStyleBackgroundColor => '背景颜色';

  @override
  String get subtitleStylePosition => '位置';

  @override
  String get subtitleStylePositionDefault => '默认';

  @override
  String get subtitleStyleColorWhite => '白色';

  @override
  String get subtitleStyleColorYellow => '黄色';

  @override
  String get subtitleStyleColorCyan => '青色';

  @override
  String get subtitleStyleColorGreen => '绿色';

  @override
  String get subtitleStyleColorBlack => '黑色';

  @override
  String get subtitleStyleColorGray => '灰色';

  @override
  String get subtitleStyleReset => '重置';

  @override
  String get subtitleStyleDone => '完成';

  @override
  String get subtitleStyleHint =>
      '适用于文本字幕。带样式的字幕（ASS）保留其自身外观，仅应用大小。重置会恢复播放器自身的外观。';

  @override
  String get subtitleStylePreviewSample => '你的字幕将显示为这样。';

  @override
  String subtitleStylePercent(int percent) {
    return '$percent%';
  }

  @override
  String subtitleStylePositionRaised(int percent) {
    return '+$percent%';
  }

  @override
  String get subtitleStyleColorLightGray => '浅灰色';

  @override
  String get subtitleStyleColorDarkGray => '深灰色';

  @override
  String get subtitleStyleColorOrange => '橙色';

  @override
  String get subtitleStyleColorRed => '红色';

  @override
  String get subtitleStyleColorMagenta => '洋红色';

  @override
  String get subtitleStyleColorBlue => '蓝色';
}
