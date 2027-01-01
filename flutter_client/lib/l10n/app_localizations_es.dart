// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Spanish Castilian (`es`).
class AppLocalizationsEs extends AppLocalizations {
  AppLocalizationsEs([String locale = 'es']) : super(locale);

  @override
  String get navHome => 'Inicio';

  @override
  String get navSearch => 'Buscar';

  @override
  String get navLiveTv => 'Televisión en vivo';

  @override
  String get navVod => 'Cine';

  @override
  String get navSeries => 'Serie';

  @override
  String get navDvr => 'DVR';

  @override
  String get navRequests => 'Solicitudes';

  @override
  String get navNotifications => 'Notificaciones';

  @override
  String get navSettings => 'Ajustes';

  @override
  String get navNowPlaying => 'Reproduciendo';

  @override
  String get navMore => 'Más';

  @override
  String get notificationsDesktopOpen => 'Abrir';

  @override
  String get appBackToExit => 'Pulse atrás de nuevo para salir';

  @override
  String get appDeepLinkNotFoundTitle => 'No se pudo abrir el enlace';

  @override
  String get appDeepLinkNotFoundBody =>
      'Este canal o título no está en su lista de reproducción actual.';

  @override
  String get appRecordingScheduling => 'Grabación en programación…';

  @override
  String appRecordingScheduled(String title) {
    return 'Grabación programada: $title';
  }

  @override
  String appRecordingFailed(String error) {
    return 'No se pudo programar la grabación: $error';
  }

  @override
  String get appNotConfigured => 'Conecta tu servicio en Ajustes';

  @override
  String get cancel => 'Cancelar';

  @override
  String get disconnect => 'Desconectar';

  @override
  String get unknown => 'Desconocido';

  @override
  String get admin => 'Administración';

  @override
  String get mediaCategoryFilterButton => 'Filter';

  @override
  String get mediaCategorySortButton => 'Ordenar';

  @override
  String get mediaCategoryFilterScreenTitle => 'Categories';

  @override
  String get liveTvViewModeList => 'List';

  @override
  String get liveTvViewModeGrid => 'Grid';

  @override
  String get liveTvViewModeEpg => 'EPG';

  @override
  String get liveTvSearchHint => 'Buscar…';

  @override
  String get liveTvUpcomingAirings => 'Próximamente';

  @override
  String get liveTvSearchFilterAll => 'Todo';

  @override
  String get liveTvShowResultsLoading => 'Buscando programas…';

  @override
  String get liveTvOnNow => 'En vivo';

  @override
  String liveTvAiringUntil(String time) {
    return 'Hasta $time';
  }

  @override
  String liveTvAiringTomorrow(String time) {
    return 'Mañana $time';
  }

  @override
  String liveTvMoreAirings(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '+$count más',
      one: '+1 más',
    );
    return '$_temp0';
  }

  @override
  String get liveTvNoChannels => 'No hay canales disponibles';

  @override
  String get liveTvAllChannels => 'Todos los canales';

  @override
  String get liveTvFavorites => '★ Favoritos';

  @override
  String get liveTvNoProgram => 'Sin información de programa';

  @override
  String get liveTvNext => 'SIGUIENTE';

  @override
  String get liveTvRecord => 'Grabar';

  @override
  String get liveTvRecording => 'Grabando';

  @override
  String get liveTvFavorite => 'Favorito';

  @override
  String get liveTvRemoveFavorite => 'Quitar de favoritos';

  @override
  String get liveTvCatchupShows => 'Programas de catchup';

  @override
  String get catchupShowsEmpty => 'No hay programas de catchup disponibles';

  @override
  String get catchupShowsLoading => 'Cargando programas de catchup…';

  @override
  String get liveTvAddMultiview => 'Añadir a Multivista';

  @override
  String get liveTvRemoveMultiview => 'Quitar de Multivista';

  @override
  String get liveTvMultiviewFull =>
      'Multivista está lleno (máx. 9 transmisiones)';

  @override
  String get multiviewTitle => 'Multivista';

  @override
  String get multiviewEmpty =>
      'Sin transmisiones - mantén pulsado un canal en Live TV y elige Añadir a Multivista';

  @override
  String get multiviewMove => 'Mover';

  @override
  String get multiviewOpenFullscreen => 'Abrir en pantalla completa';

  @override
  String get multiviewMakeFeatured => 'Destacar';

  @override
  String get multiviewPictureInPicture => 'Imagen en imagen';

  @override
  String get multiviewBackToGrid => 'Volver a la cuadrícula';

  @override
  String get multiviewMute => 'Silenciar';

  @override
  String get multiviewUnmute => 'Activar sonido';

  @override
  String get multiviewRemove => 'Quitar de Multivista';

  @override
  String get multiviewRetry =>
      'No se pudo reproducir - selecciona para reintentar';

  @override
  String get multiviewCurrentSelection => 'Selección actual';

  @override
  String get multiviewNew => 'Nueva multivista…';

  @override
  String get multiviewSaveSelection => 'Guardar selección actual…';

  @override
  String get multiviewSaveTo => 'Guardar en una multivista…';

  @override
  String multiviewEdit(String name) {
    return 'Editar $name';
  }

  @override
  String get multiviewName => 'Nombre';

  @override
  String get multiviewNameTaken => 'Ya tienes una multivista con este nombre';

  @override
  String get multiviewRename => 'Cambiar nombre';

  @override
  String get multiviewDelete => 'Eliminar';

  @override
  String multiviewDeleteConfirm(String name) {
    return '¿Eliminar $name?';
  }

  @override
  String multiviewChannelCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count canales',
      one: '1 canal',
    );
    return '$_temp0';
  }

  @override
  String get multiviewUnavailableChannel => 'Canal no disponible';

  @override
  String multiviewMoveUp(String channel) {
    return 'Subir $channel';
  }

  @override
  String get multiviewNoneAvailable =>
      'Ninguno de los canales de esta multivista está disponible';

  @override
  String get multiviewManageTitle => 'Gestionar Multivista';

  @override
  String get multiviewClearAll => 'Quitar todo';

  @override
  String multiviewRemoveChannel(String channel) {
    return 'Quitar $channel';
  }

  @override
  String get close => 'Cerrar';

  @override
  String get catchupBadgeAvailable => 'Catchup disponible';

  @override
  String catchupBadgeAvailableDays(int days) {
    return 'Catchup disponible: $days d';
  }

  @override
  String get catchupProgramReplayable => 'Repetición por catchup disponible';

  @override
  String get epgPreviousDay => 'Día anterior';

  @override
  String get epgNow => 'Ahora';

  @override
  String get epgNextDay => 'Día siguiente';

  @override
  String get epgChannels => 'CANALES';

  @override
  String get epgNoData => 'No hay datos de EPG';

  @override
  String get epgProgramScheduledToRecord => 'Programado para grabar';

  @override
  String get epgProgramCurrentlyRecording => 'Grabando ahora';

  @override
  String get epgToday => 'Hoy';

  @override
  String get epgTomorrow => 'Mañana';

  @override
  String get epgYesterday => 'Ayer';

  @override
  String get epgLiveBadge => 'EN VIVO';

  @override
  String get epgReplayBadge => 'REPETIR';

  @override
  String get epgBadgeNew => 'NUEVO';

  @override
  String get epgBadgePremiere => 'ESTRENO';

  @override
  String get epgBadgeRepeat => 'REPETICIÓN';

  @override
  String epgSeasonEpisode(int season, int episode) {
    return 'T$season E$episode';
  }

  @override
  String epgSeasonNumber(int season) {
    return 'Temporada $season';
  }

  @override
  String epgEpisodeNumber(int episode) {
    return 'Episodio $episode';
  }

  @override
  String epgDurationMinutes(int minutes) {
    return '$minutes min';
  }

  @override
  String epgDurationHours(int hours) {
    return '$hours h';
  }

  @override
  String epgDurationHoursMinutes(int hours, int minutes) {
    return '$hours h $minutes min';
  }

  @override
  String epgTimeLeft(String duration) {
    return 'Quedan $duration';
  }

  @override
  String epgStartsIn(String duration) {
    return 'Empieza en $duration';
  }

  @override
  String get epgEnded => 'Finalizado';

  @override
  String get epgWatchLive => 'Ver en directo';

  @override
  String get epgPreview => 'Vista previa';

  @override
  String get epgWatchReplay => 'Ver repetición';

  @override
  String get epgMoreOptions => 'Más opciones';

  @override
  String get epgKeyOk => 'OK';

  @override
  String get epgKeyHoldOk => 'Mantén OK';

  @override
  String epgSweepCompactLabel(int percent) {
    return 'Guía $percent %';
  }

  @override
  String get epgSweepLoadingTitle => 'Cargando guía de programación';

  @override
  String epgSweepLoadingBody(int loaded, int total) {
    return '$loaded de $total canales';
  }

  @override
  String get playerGoBack => 'Volver';

  @override
  String get playerResumeWatching => 'Continuar viendo';

  @override
  String get playerContinue => 'Continuar';

  @override
  String playerFromTime(String time) {
    return 'Desde $time';
  }

  @override
  String get playerStartFromBeginning => 'Empezar desde el principio';

  @override
  String get playerWatchLive => 'Ver en directo';

  @override
  String get dvrRecordingInProgress => 'Grabación en curso';

  @override
  String get dvrFinishing => 'Finalizando la grabación…';

  @override
  String get dvrStreamStopped =>
      'La reproducción de esta grabación se ha detenido.';

  @override
  String get playerPlay => 'Reproducir';

  @override
  String get playerResume => 'Reanudar';

  @override
  String get playerClearProgress => 'Borrar progreso';

  @override
  String get playerProgressCleared => 'Progreso borrado';

  @override
  String get playerSkipPreviousTooltip => 'Canal anterior';

  @override
  String get playerSkipNextTooltip => 'Canal siguiente';

  @override
  String get playerEpisodesTooltip => 'Episodios';

  @override
  String get playerEpisodePickerTitle => 'Episodios';

  @override
  String get playerNowPlayingMovie => 'Película';

  @override
  String get playerNowPlayingSeries => 'Serie';

  @override
  String playerNowPlayingSeasonEpisode(int season, int episode) {
    return 'T$season · E$episode';
  }

  @override
  String get playerCommercialSkipped => 'Anuncio omitido';

  @override
  String get playerSkipCommercial => 'Omitir anuncio';

  @override
  String get playerSkipCredits => 'Omitir créditos';

  @override
  String get playerSkipIntro => 'Omitir introducción';

  @override
  String get playerUpNext => 'A continuación';

  @override
  String playerEndsAt(String time) {
    return 'Termina a las $time';
  }

  @override
  String get playerUpNextPlay => 'Reproducir siguiente';

  @override
  String get playerUpNextDismiss => 'Descartar';

  @override
  String get playerLiveStreamEnded => 'Transmisión finalizada';

  @override
  String get playerReturningToMenu => 'Volviendo al menú…';

  @override
  String get playerLoadingStream => 'Cargando transmisión…';

  @override
  String get searchHint => 'Buscar Televisión en vivo, cine y series…';

  @override
  String get searchSectionLiveTv => 'Televisión en vivo';

  @override
  String get searchSectionMovies => 'Cine';

  @override
  String get searchSectionSeries => 'Serie';

  @override
  String get searchSectionRecordings => 'Grabaciones';

  @override
  String get vodSearchHint => 'Buscar…';

  @override
  String get seriesSearchHint => 'Buscar…';

  @override
  String get settingsTitle => 'Ajustes';

  @override
  String get settingsGeneral => 'General';

  @override
  String get settingsGeneralSubtitle => 'Idioma, conexión y cuenta';

  @override
  String get settingsIntegrations => 'Integraciones';

  @override
  String get settingsIntegrationsSubtitle => 'SIMKL, TheIntroDB y más';

  @override
  String get settingsAppearance => 'Apariencia';

  @override
  String get settingsAppearanceSubtitle => 'Diseño, EPG y pantalla';

  @override
  String get settingsPlayback => 'Reproducción';

  @override
  String get settingsPlaybackSubtitle => 'Reproductor, proxy y DVR';

  @override
  String get settingsReleaseNotesSubtitle => 'Novedades de esta versión';

  @override
  String get settingsSectionLanguageRegion => 'Idioma y región';

  @override
  String get settingsSectionLayout => 'Diseño';

  @override
  String get settingsSectionDisplay => 'Pantalla';

  @override
  String get settingsSectionAndroidHomeScreen =>
      'Pantalla de inicio de Android TV';

  @override
  String get settingsAndroidHomeWatchNext => 'Seguir viendo';

  @override
  String get settingsAndroidHomeWatchNextHint =>
      'Muestra Seguir viendo, con los próximos episodios incluidos, como una fila de M3U TV en la pantalla de inicio y en su fila Ver a continuación, con barras de progreso.';

  @override
  String get settingsAndroidHomeOnNow => 'Canal En emisión';

  @override
  String get settingsAndroidHomeOnNowHint =>
      'Añade a la pantalla de inicio una fila con tus canales de TV en directo y lo que se emite en ellos, en tu orden de TV en directo. Se actualiza aunque la app esté cerrada.';

  @override
  String get settingsAndroidHomeSports => 'Canal de deportes';

  @override
  String get settingsAndroidHomeSportsHint =>
      'Añade a la pantalla de inicio una fila con los partidos de hoy que emiten tus canales, como en la fila de Deportes del inicio.';

  @override
  String get settingsSectionFilters => 'Filtros';

  @override
  String get settingsSectionStreaming => 'Transmisión';

  @override
  String get settingsSectionLiveTv => 'Televisión en vivo';

  @override
  String get settingsSectionServices => 'Servicios';

  @override
  String get settingsIntroDb => 'TheIntroDB';

  @override
  String get settingsIntroDbSubtitle =>
      'Muestra Omitir introducción y Omitir créditos con marcas de tiempo de la comunidad';

  @override
  String get settingsLanguage => 'Idioma';

  @override
  String get settingsLanguageSystem => 'Idioma del sistema';

  @override
  String get settingsLangEnglish => 'Inglés';

  @override
  String get settingsLangGerman => 'Alemán';

  @override
  String get settingsLangSpanish => 'Español';

  @override
  String get settingsLangFrench => 'Francés';

  @override
  String get settingsLangChinese => 'Chino (Simplificado)';

  @override
  String get settingsConnection => 'Conexión';

  @override
  String get settingsStatusConnected => 'Conectado';

  @override
  String get settingsStatusUnavailable => 'No disponible';

  @override
  String get settingsStatusLabel => 'Estado';

  @override
  String get settingsSourceLabel => 'Fuente';

  @override
  String get settingsServerTimezone => 'Zona horaria del servidor';

  @override
  String get settingsLastError => 'Último error';

  @override
  String get settingsRetryConnection => 'Reintentar conexión';

  @override
  String get settingsEditServer => 'Editar configuración del servidor';

  @override
  String get settingsActiveViewer => 'Usuario activo';

  @override
  String get settingsClearCacheConfirm => 'Borrar y actualizar';

  @override
  String get settingsCacheCleared =>
      'Caché borrada. El contenido se está actualizando en segundo plano.';

  @override
  String get settingsClearCacheEpgHint =>
      'La guía actual sigue visible mientras se recarga';

  @override
  String get settingsClearCacheImagesHint =>
      'Pósteres y logotipos se recargan al navegar';

  @override
  String get settingsEpgCacheCleared =>
      'La guía se está actualizando en segundo plano.';

  @override
  String get settingsImageCacheCleared => 'Caché de imágenes borrada.';

  @override
  String get settingsCacheSubtitle =>
      'El contenido en caché carga al instante. Los datos se actualizan automáticamente en segundo plano.';

  @override
  String get settingsStorage => 'Almacenamiento';

  @override
  String get settingsStorageSubtitle => 'Listas guardadas, guía e imágenes';

  @override
  String get settingsStorageTotal => 'Total';

  @override
  String get settingsStorageGuide => 'Guía';

  @override
  String get settingsStorageArtwork => 'Imágenes';

  @override
  String get settingsStorageCalculating => 'Calculando...';

  @override
  String get settingsStorageUnavailable => 'No disponible';

  @override
  String settingsStorageItems(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString elementos',
      one: '1 elemento',
    );
    return '$_temp0';
  }

  @override
  String get settingsStorageNotStored => 'No guardada en este dispositivo';

  @override
  String get settingsStorageKeepPlaylists =>
      'Listas guardadas en este dispositivo';

  @override
  String settingsStorageKeepPlaylistsValue(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Las $count más recientes',
      one: 'Solo la lista activa',
    );
    return '$_temp0';
  }

  @override
  String get settingsStorageClearPlaylistTitle =>
      '¿Borrar el contenido guardado?';

  @override
  String settingsStorageClearPlaylistBody(String name) {
    return 'Los canales, películas, series y la guía de $name se eliminan de este dispositivo. Se vuelven a descargar la próxima vez que cambies a esta lista.';
  }

  @override
  String settingsStorageClearActiveBody(String name) {
    return 'Los canales, películas y series de $name se eliminan y se vuelven a descargar ahora.';
  }

  @override
  String get settingsStorageClear => 'Borrar';

  @override
  String get settingsStorageCleared => 'Contenido guardado borrado.';

  @override
  String get settingsStorageGuideData => 'Datos de la guía';

  @override
  String settingsStorageProgrammes(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString programas',
      one: '1 programa',
    );
    return '$_temp0';
  }

  @override
  String get settingsStorageClearGuideTitle =>
      '¿Actualizar los datos de la guía?';

  @override
  String get settingsStorageArtworkCache => 'Caché de imágenes';

  @override
  String get settingsStorageClearArtworkTitle => '¿Borrar las imágenes?';

  @override
  String get settingsStorageClearAll => 'Borrar todo';

  @override
  String get settingsStorageClearAllBody =>
      'Se eliminan el contenido guardado de las demás listas y todas las imágenes. Los canales, películas, series y la guía de la lista activa se vuelven a descargar ahora.';

  @override
  String get settingsEpgRefreshInterval => 'Intervalo de actualización de EPG';

  @override
  String settingsEpgDurationMinutes(int count) {
    return '$count min';
  }

  @override
  String get settingsEpgDurationHour => '1 hora';

  @override
  String settingsEpgDurationHours(int count) {
    return '$count horas';
  }

  @override
  String get settingsManageViewers => 'Gestionar usuarios';

  @override
  String get settingsAddViewer => 'Nuevo usuario';

  @override
  String get settingsSwitchViewer => 'Cambiar usuario';

  @override
  String get settingsViewerNameLabel => 'Nombre de usuario';

  @override
  String get settingsCreate => 'Crear';

  @override
  String get settingsAccount => 'Cuenta';

  @override
  String get settingsProxyPlayback => 'Reproducción por proxy';

  @override
  String get settingsProxyPlaybackSubtitle =>
      'Transmite a través del proxy de m3u-editor con un perfil de transcodificación opcional para este dispositivo.';

  @override
  String get settingsProxyUse => 'Usar proxy';

  @override
  String get settingsProxyForced =>
      'El proxy está habilitado a nivel de lista y no se puede desactivar.';

  @override
  String get settingsProxyLiveProfile => 'Perfil de transcodificación en vivo';

  @override
  String get settingsProxyVodProfile =>
      'Perfil de transcodificación de VOD y series';

  @override
  String get settingsProxyProfileDefault => 'Predeterminado';

  @override
  String get settingsProxyProfileDirect => 'Directo (sin transcodificación)';

  @override
  String get settingsProxyNoProfiles =>
      'No hay perfiles de transcodificación disponibles; las transmisiones usan el proxy directo.';

  @override
  String get settingsDvr => 'DVR';

  @override
  String get settingsDvrSubtitle =>
      'Ajustes para la reproducción de contenido grabado.';

  @override
  String get settingsComskip => 'Omisión de anuncios';

  @override
  String get settingsComskipSubtitle =>
      'Controla cómo reacciona el reproductor a los anuncios detectados en las grabaciones DVR.';

  @override
  String get settingsComskipAutoSkip => 'Omitir anuncios automáticamente';

  @override
  String get settingsParentalControls => 'Control parental';

  @override
  String get settingsParentalControlsSubtitle =>
      'Oculta las categorías elegidas tras un PIN';

  @override
  String get settingsParentalControlsEnabled =>
      'Bloquear categorías con un PIN';

  @override
  String get settingsParentalControlsEnabledHint =>
      'Las categorías bloqueadas se ocultan en toda la app hasta que se introduce el PIN.';

  @override
  String get settingsParentalControlsChangePin => 'Cambiar PIN';

  @override
  String get settingsParentalControlsAutoLockAdult =>
      'Bloquear automáticamente las categorías para adultos';

  @override
  String get settingsParentalControlsAutoLockAdultHint =>
      'Categorías con nombres como 18+, XXX o Adults, incluidas las nuevas';

  @override
  String get settingsParentalControlsShowLocked =>
      'Mostrar contenido bloqueado';

  @override
  String get settingsParentalControlsShowLockedHint =>
      'Se vuelve a bloquear al salir de la app o tras 30 minutos sin uso';

  @override
  String get settingsParentalControlsLockedCategories =>
      'Categorías bloqueadas';

  @override
  String settingsParentalControlsLockedCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString bloqueadas',
      one: '1 bloqueada',
      zero: 'Ninguna bloqueada',
    );
    return '$_temp0';
  }

  @override
  String get settingsParentalControlsAutoLocked => 'Bloqueada automáticamente';

  @override
  String get settingsParentalControlsNoCategories =>
      'No hay categorías en esta lista';

  @override
  String get settingsParentalPinEnter => 'Introduce el PIN';

  @override
  String get settingsParentalPinChoose => 'Elige un PIN';

  @override
  String get settingsParentalPinRepeat => 'Repite el PIN';

  @override
  String get settingsParentalPinHint => 'De 4 a 8 dígitos';

  @override
  String get settingsParentalPinWrong => 'PIN incorrecto';

  @override
  String get settingsParentalPinMismatch => 'Los PIN no coinciden';

  @override
  String get settingsParentalPinSubmit => 'Aceptar';

  @override
  String settingsParentalPinLockedOut(int minutes) {
    String _temp0 = intl.Intl.pluralLogic(
      minutes,
      locale: localeName,
      other:
          'Demasiados PIN incorrectos. Inténtalo de nuevo en $minutes minutos.',
      one: 'Demasiados PIN incorrectos. Inténtalo de nuevo en 1 minuto.',
    );
    return '$_temp0';
  }

  @override
  String get settingsDisconnectTitle => '¿Desconectar?';

  @override
  String get settingsDisconnectBody =>
      'Se cerrará tu sesión y deberás volver a introducir tus credenciales para reconectarte.';

  @override
  String get settingsDisconnectConfirm => 'Desconectar';

  @override
  String get settingsPlaylists => 'Listas de reproducción';

  @override
  String get settingsPlaylistActive => 'Lista de reproducción activa';

  @override
  String get settingsAddPlaylist => 'Añadir lista de reproducción';

  @override
  String get settingsSwitchPlaylist => 'Cambiar a esta lista de reproducción';

  @override
  String get settingsRenamePlaylist => 'Cambiar nombre';

  @override
  String get settingsRemovePlaylist => 'Eliminar lista de reproducción';

  @override
  String get settingsRemovePlaylistTitle => '¿Eliminar lista de reproducción?';

  @override
  String settingsRemovePlaylistBody(String name) {
    return '$name se eliminará de este dispositivo. Puedes volver a añadirla en cualquier momento.';
  }

  @override
  String get settingsDisconnectBodyOtherPlaylists =>
      'Se cerrará la sesión de esta lista de reproducción y se eliminará de este dispositivo. Tus otras listas de reproducción guardadas seguirán disponibles para volver a conectarte.';

  @override
  String get settingsPlaylistNameLabel => 'Nombre';

  @override
  String get settingsSave => 'Guardar';

  @override
  String settingsSwitchPlaylistFailed(String error) {
    return 'No se pudo cambiar de lista de reproducción: $error';
  }

  @override
  String get settingsTabSaved => 'Guardadas';

  @override
  String get settingsSavedPlaylistsTitle => 'Listas de reproducción guardadas';

  @override
  String get settingsSavedPlaylistsSubtitle =>
      'Vuelve a conectarte a una lista de reproducción guardada en este dispositivo, o añade una nueva desde Vincular o Iniciar sesión.';

  @override
  String get settingsApp => 'Aplicación';

  @override
  String get settingsAppVersion => 'Versión';

  @override
  String get settingsAppUpdateStatus => 'Actualización';

  @override
  String get settingsAppVersionChecking => 'Buscando actualizaciones…';

  @override
  String get settingsAppUpToDate => 'Actualizado';

  @override
  String settingsAppUpdateAvailable(String version) {
    return 'Actualización disponible: $version';
  }

  @override
  String get settingsAppUpdateNoticeTitle =>
      'Actualización de la app disponible';

  @override
  String settingsAppUpdateNoticeBody(String version) {
    return 'La versión $version está lista para instalar.';
  }

  @override
  String get appUpdateTitle => 'Actualizar M3U TV';

  @override
  String get appUpdateInstall => 'Instalar actualización';

  @override
  String appUpdateNoticeInstallBody(String version) {
    return 'La versión $version está lista. Selecciona para descargarla e instalarla.';
  }

  @override
  String get appUpdatePermissionMessage =>
      'Para actualizarse, M3U TV necesita permiso para instalar aplicaciones. Abre los ajustes, permite que M3U TV instale aplicaciones desconocidas y vuelve aquí.';

  @override
  String get appUpdateOpenSettings => 'Abrir ajustes';

  @override
  String appUpdateDownloading(String version) {
    return 'Descargando la versión $version...';
  }

  @override
  String appUpdateProgress(String received, String total) {
    return '$received de $total MB';
  }

  @override
  String appUpdateProgressUnknown(String received) {
    return '$received MB';
  }

  @override
  String get appUpdateConfirm =>
      'Confirma la actualización cuando Android lo pida. M3U TV se cerrará durante la instalación; ábrela de nuevo para usar la nueva versión.';

  @override
  String get appUpdateRetry => 'Reintentar';

  @override
  String get appUpdateDownloadFailed =>
      'La descarga falló. Comprueba tu conexión e inténtalo de nuevo.';

  @override
  String get appUpdateChecksumFailed =>
      'La descarga no coincidía con la suma de comprobación publicada, así que se descartó. Inténtalo de nuevo.';

  @override
  String get appUpdateCancelled => 'Se canceló la actualización.';

  @override
  String get appUpdateConflict =>
      'Android no actualizará esta copia de M3U TV porque se instaló desde otra fuente (como Google Play). Desinstálala y luego instala la última versión desde GitHub.';

  @override
  String get appUpdateStorage =>
      'No hay suficiente espacio libre para instalar la actualización.';

  @override
  String appUpdateInstallFailed(String reason) {
    return 'No se pudo instalar la actualización: $reason';
  }

  @override
  String get settingsAppScanQr => 'Escanear para abrir en tu teléfono';

  @override
  String get settingsReleaseNotesTab => 'Novedades';

  @override
  String get settingsReleaseNotesLoading => 'Cargando notas de la versión…';

  @override
  String get settingsReleaseNotesError =>
      'No se pudieron cargar las notas de la versión. Comprueba tu conexión e inténtalo de nuevo.';

  @override
  String get settingsReleaseNotesRetry => 'Reintentar';

  @override
  String get settingsReleaseNotesCurrentBadge => 'Actual';

  @override
  String get settingsReleaseNotesNewBadge => 'Nueva';

  @override
  String settingsReleaseNotesYouAreOn(String version) {
    return 'Tienes la versión $version';
  }

  @override
  String settingsReleaseNotesNewerCount(int count) {
    return '$count más recientes';
  }

  @override
  String get settingsReleaseNotesUpToDate => 'Tienes la última versión';

  @override
  String get settingsReleaseNotesNoneForVersion =>
      'No hay notas para esta versión.';

  @override
  String get settingsReleaseNotesSelectVersion => 'Seleccionar una versión';

  @override
  String settingsReleaseNotesFeatureCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count novedades',
      one: '1 novedad',
    );
    return '$_temp0';
  }

  @override
  String settingsReleaseNotesFixCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count correcciones',
      one: '1 corrección',
    );
    return '$_temp0';
  }

  @override
  String get settingsReleaseNotesOlder => 'Versión anterior';

  @override
  String get settingsReleaseNotesNewer => 'Versión más reciente';

  @override
  String get settingsReleaseNotesHintVersions => 'Cambiar versión';

  @override
  String get settingsReleaseNotesHintScroll => 'Desplazar';

  @override
  String get settingsFillAllFields => 'Por favor completa todos los campos';

  @override
  String get settingsConnectionSettings => 'Configuración de conexión';

  @override
  String get settingsConnectionSettingsSubtitle =>
      'Ingresa los datos de tu Xtream Codes';

  @override
  String get settingsConnectionSettingsHelp =>
      'Usa los datos de conexión Xtream de la lista de reproducción de m3u-editor, no tu inicio de sesión web de m3u-editor. Necesitas la URL del servidor, el nombre de usuario Xtream y la contraseña Xtream.';

  @override
  String get settingsServerUrl => 'URL del servidor';

  @override
  String get settingsServerUrlLocked => 'Usando el servidor de esta app';

  @override
  String get settingsUsername => 'Usuario';

  @override
  String get settingsPassword => 'Contraseña';

  @override
  String get settingsConnect => 'Conectar';

  @override
  String get settingsPairWithCode => 'Vincular con código';

  @override
  String get settingsTabPair => 'Vincular';

  @override
  String get settingsTabSignIn => 'Iniciar sesión';

  @override
  String get settingsPairTabSubtitle =>
      'Introduce la dirección de tu servidor y luego vincula este televisor con un código.';

  @override
  String get pairingEnterServerFirst => 'Ingresa primero la URL de tu servidor';

  @override
  String get pairingErrorGeneric =>
      'La vinculación falló o el código expiró. Inténtalo de nuevo.';

  @override
  String get pairingScanQr =>
      'Escanea para abrir la página de vinculación en tu teléfono';

  @override
  String get pairingCopyCode => 'Copiar código';

  @override
  String get pairingCodeCopied => 'Copiado';

  @override
  String get pairingOpenBrowser => 'Abrir en el navegador';

  @override
  String get pairingPendingGoTo => 'En tu teléfono u ordenador, ve a:';

  @override
  String get pairingPendingEnterCode => 'Código de emparejamiento:';

  @override
  String get pairingPendingWaiting => 'Esperando aprobación…';

  @override
  String get homeContinueWatching => 'Continuar viendo';

  @override
  String get homeNoContinueWatching => 'Nada para continuar viendo';

  @override
  String get homeViewAll => 'Ver todo';

  @override
  String homeContinueWatchingMoreCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '+$count más',
      one: '+1 más',
    );
    return '$_temp0';
  }

  @override
  String get homeUpNext => 'A continuación';

  @override
  String get homeScreenOnNowChannel => 'En emisión';

  @override
  String homeScreenOnNowDescription(String channel, String start, String end) {
    return '$channel · $start - $end';
  }

  @override
  String get continueWatchingItemUnavailable =>
      'Este contenido ya no está disponible';

  @override
  String get homeNoLiveTv => 'No hay Televisión en vivo disponible';

  @override
  String get homeFavoriteChannels => 'Canales favoritos';

  @override
  String get homeNoFavoriteChannels => 'No hay canales favoritos disponibles';

  @override
  String get homeNoMovies => 'No hay cine disponible';

  @override
  String get homeMovie => 'Película';

  @override
  String get homeBrowseLiveTv => 'Explorar todos los canales';

  @override
  String get homeBrowseSports =>
      'Todos los partidos de tus ligas, con resultados en directo';

  @override
  String homeSportsStartsAt(String time) {
    return 'Empieza a las $time';
  }

  @override
  String homeSportsOnChannels(String channels) {
    return 'En $channels';
  }

  @override
  String get homeBrowseMovies => 'Explorar todas las películas';

  @override
  String get homeBrowseSeries => 'Explorar todas las series';

  @override
  String homeBrowseCategory(String category) {
    return 'Todo en $category';
  }

  @override
  String get homeNothingToShow => 'Aún no hay nada que mostrar';

  @override
  String get notificationsTitle => 'Notificaciones';

  @override
  String get notificationsTabNotifications => 'Notificaciones';

  @override
  String get notificationsTabChannelSettings => 'Ajustes de canales';

  @override
  String get notificationsMarkAllRead => 'Marcar todo como leído';

  @override
  String get notificationsEmpty => 'Aún no hay notificaciones';

  @override
  String get notificationsEmptyFiltered =>
      'No hay notificaciones para tus canales suscritos';

  @override
  String get notificationsChannelSubscriptions => 'Suscripciones de canales';

  @override
  String get notificationsChannelSubtitle =>
      'Selecciona qué canales quieres recibir. Deja todos sin seleccionar para recibir todo.';

  @override
  String get notificationsAllChannels => 'Todos los canales';

  @override
  String get notificationsNoChannels =>
      'Aún no hay canales — aparecerán aquí cuando lleguen notificaciones.';

  @override
  String get notificationsJustNow => 'justo ahora';

  @override
  String notificationsMinutesAgo(int count) {
    return 'hace ${count}m';
  }

  @override
  String notificationsHoursAgo(int count) {
    return 'hace ${count}h';
  }

  @override
  String notificationsDaysAgo(int count) {
    return 'hace ${count}d';
  }

  @override
  String notificationsReceivedAt(String time) {
    return 'Recibido $time';
  }

  @override
  String notificationsReadAt(String time) {
    return 'Leído $time';
  }

  @override
  String get homeNoSeries => 'No hay series disponibles';

  @override
  String get homeDvrRecordings => 'Grabaciones DVR';

  @override
  String get homeDvrRecordingsBrowse =>
      'Explora las grabaciones completadas y en curso';

  @override
  String homeSeason(int number) {
    return 'Temporada $number';
  }

  @override
  String get seriesSeasons => 'Temporadas';

  @override
  String get seriesCast => 'Reparto';

  @override
  String get relatedTitle => 'Relacionados';

  @override
  String seriesEpisodeCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count episodios',
      one: '1 episodio',
    );
    return '$_temp0';
  }

  @override
  String seriesPlayEpisode(int season, int episode) {
    return 'Reproducir T${season}E$episode';
  }

  @override
  String seriesResumeEpisode(int season, int episode) {
    return 'Reanudar T${season}E$episode';
  }

  @override
  String get seriesMarkWatched => 'Marcar como visto';

  @override
  String get seriesMarkUnwatched => 'Marcar como no visto';

  @override
  String get seriesMarkedWatched => 'Marcado como visto';

  @override
  String get seriesMarkedUnwatched => 'Marcado como no visto';

  @override
  String get seriesMarkSyncFailed =>
      'No se pudo sincronizar el estado de visto';

  @override
  String seriesMarkSeasonPrompt(int number) {
    return '¿Actualizar el estado de visto de todos los episodios de la temporada $number?';
  }

  @override
  String get traktWatchHistory => 'Historial de visionado';

  @override
  String get traktWatchHistorySubtitle =>
      'Sincroniza tu historial de visionado con Trakt para seguir el progreso entre apps y servicios.';

  @override
  String get traktNotConfigured =>
      'Las credenciales del cliente Trakt no están configuradas.';

  @override
  String get traktNotConfiguredHint =>
      'Registra una app en trakt.tv/oauth/applications y establece el client ID y secret vía --dart-define en tiempo de compilación.';

  @override
  String get traktConnectPrompt =>
      'Conecta tu cuenta de Trakt para registrar automáticamente lo que ves.';

  @override
  String get traktConnectButton => 'Conectar con Trakt';

  @override
  String get traktScanQr => 'Escanear para abrir en tu teléfono';

  @override
  String get traktOpenBrowser => 'Abrir en el navegador';

  @override
  String get traktPendingGoTo => 'En tu teléfono u ordenador, ve a:';

  @override
  String get traktPendingEnterCode => 'Luego introduce este código:';

  @override
  String get traktPendingWaiting => 'Esperando autorización…';

  @override
  String get traktConnected => 'Conectado a Trakt';

  @override
  String traktConnectedAs(String account) {
    return 'Conectado a Trakt como $account';
  }

  @override
  String get traktDisconnectButton => 'Desconectar Trakt';

  @override
  String get traktName => 'Trakt';

  @override
  String get simklName => 'Simkl';

  @override
  String serverWatchHistoryActive(String service) {
    return 'M3U Editor envía el progreso de reproducción de este inicio de sesión a $service.';
  }

  @override
  String serverWatchHistoryActiveAs(String service, String account) {
    return 'M3U Editor envía el progreso de reproducción de este inicio de sesión a $service como $account.';
  }

  @override
  String serverWatchHistoryOverrideHint(String service) {
    return 'Conéctate aquí para usar tu propia cuenta de $service en este dispositivo.';
  }

  @override
  String get serverWatchHistoryOverridden =>
      'Este dispositivo envía su reproducción a la cuenta conectada aquí. Desconéctala para usar la cuenta del servidor.';

  @override
  String get simklConnectPrompt =>
      'Conecta tu cuenta de Simkl para registrar automáticamente lo que ves.';

  @override
  String get simklConnectButton => 'Conectar con Simkl';

  @override
  String get simklConnected => 'Conectado a Simkl';

  @override
  String simklConnectedAs(String account) {
    return 'Conectado a Simkl como $account';
  }

  @override
  String get simklDisconnectButton => 'Desconectar Simkl';

  @override
  String get simklNotConfigured =>
      'El ID de cliente de Simkl no está configurado.';

  @override
  String get simklNotConfiguredHint =>
      'Registra una aplicación en simkl.com/settings/developer y define el ID de cliente con --dart-define=SIMKL_CLIENT_ID.';

  @override
  String get mdblistName => 'MDBList';

  @override
  String get mdblistConnectPrompt =>
      'Conecta tu cuenta de MDBList para registrar automáticamente lo que ves.';

  @override
  String get mdblistConnectButton => 'Conectar con MDBList';

  @override
  String get mdblistConnected => 'Conectado a MDBList';

  @override
  String mdblistConnectedAs(String account) {
    return 'Conectado a MDBList como $account';
  }

  @override
  String get mdblistDisconnectButton => 'Desconectar MDBList';

  @override
  String get mdblistNotConfigured =>
      'El ID de cliente de MDBList no está configurado.';

  @override
  String get mdblistNotConfiguredHint =>
      'Registra una aplicación en mdblist.com/developer y define el ID de cliente con --dart-define=MDBLIST_CLIENT_ID.';

  @override
  String get vodAllMovies => 'Todo el cine';

  @override
  String get seriesAllSeries => 'Todas las series';

  @override
  String homeConnectedSource(String label) {
    return 'Fuente conectada: $label';
  }

  @override
  String get searchTypeToSearch => 'Escribe para buscar';

  @override
  String get vodPlayMovie => 'Reproducir película';

  @override
  String get vodContinueMovie => 'Continuar película';

  @override
  String get vodCast => 'Reparto';

  @override
  String get vodDirector => 'Director';

  @override
  String get vodRecorded => 'Grabado';

  @override
  String get detailDvrBadge => 'DVR';

  @override
  String get castShowAll => 'Ver todo el reparto';

  @override
  String vodTimeLeftMinutes(int minutes) {
    String _temp0 = intl.Intl.pluralLogic(
      minutes,
      locale: localeName,
      other: 'Quedan $minutes min',
      one: 'Queda 1 min',
    );
    return '$_temp0';
  }

  @override
  String vodTimeLeftHoursMinutes(int hours, int minutes) {
    return 'Quedan $hours h $minutes min';
  }

  @override
  String get navAioStreams => 'AIOStreams';

  @override
  String get aiostreamsGetStreams => 'Obtener fuentes';

  @override
  String get aiostreamsLoadingStreams => 'Cargando fuentes…';

  @override
  String get aiostreamsNoStreams => 'No se encontraron fuentes';

  @override
  String get aiostreamsSelectStream => 'Seleccionar fuente';

  @override
  String get aiostreamsLoadMore => 'Cargar más';

  @override
  String get aiostreamsSearchHint => 'Buscar películas y series…';

  @override
  String get aiostrreamsCatalogEmpty => 'Nada aquí todavía';

  @override
  String get aiostreamsToggleFavorite => 'Favorito';

  @override
  String get aiostreamsMyFavorites => 'Mis Favoritos';

  @override
  String get aiostreamsContinueWatching => 'Continuar Viendo';

  @override
  String get aiostreamsSearch => 'Buscar en AIOStreams';

  @override
  String get aiostreamsSearchResults => 'Resultados de búsqueda';

  @override
  String get aiostreamsNoResults => 'No se encontraron resultados';

  @override
  String get aiostreamsSearchAll => 'Todo';

  @override
  String get requestsTitle => 'Solicitudes';

  @override
  String get requestsTabSearch => 'Buscar';

  @override
  String get requestsTabMyRequests => 'Mis Solicitudes';

  @override
  String get requestsSearchHint => 'Buscar…';

  @override
  String get requestsNoResults => 'No se encontraron resultados';

  @override
  String get requestsAlreadyAvailable => 'Ya disponible';

  @override
  String get requestsAlreadyRequested => 'Ya solicitado';

  @override
  String get requestsRequestButton => 'Solicitar';

  @override
  String get requestsSeasonsHeading => 'Temporadas';

  @override
  String get requestsSeasonSpecials => 'Especiales';

  @override
  String get requestsSelectAllSeasons => 'Seleccionar todo';

  @override
  String get requestsClearSeasons => 'Borrar';

  @override
  String requestsSubmitted(String title) {
    return '\"$title\" fue solicitado';
  }

  @override
  String requestsSubmittedPendingApproval(String title) {
    return '\"$title\" fue enviado para aprobación';
  }

  @override
  String requestsSubmitFailed(String title, String error) {
    return 'No se pudo solicitar \"$title\": $error';
  }

  @override
  String get requestsMyRequestsEmpty => 'Todavía no has solicitado nada';

  @override
  String get requestsDismiss => 'Descartar';

  @override
  String requestsDismissFailed(String error) {
    return 'No se pudo descartar la solicitud: $error';
  }

  @override
  String get requestsStatusPendingApproval => 'Pendiente de Aprobación';

  @override
  String get requestsStatusApproved => 'Aprobado';

  @override
  String get requestsStatusRejected => 'Rechazado';

  @override
  String get requestsStatusCompleted => 'Completado';

  @override
  String get requestsStatusUnknown => 'Desconocido';

  @override
  String get dvrRecordingsTitle => 'Grabaciones';

  @override
  String get dvrRecordingsSubtitle => 'Grabaciones completadas y en curso';

  @override
  String get dvrNoRecordings => 'No hay grabaciones DVR disponibles';

  @override
  String get dvrNotConfigured =>
      'Por favor, conéctate a tu servicio en Ajustes';

  @override
  String get dvrCancel => 'Cancelar';

  @override
  String get dvrDelete => 'Eliminar';

  @override
  String dvrStopTitle(String title) {
    return 'Detener grabación — $title';
  }

  @override
  String get dvrStopMessage =>
      '¿Mantenerla en tu lista de grabaciones o eliminarla ahora?';

  @override
  String get dvrStopKeep => 'Mantener grabación';

  @override
  String get dvrStopDelete => 'Eliminar grabación';

  @override
  String get dvrStopBack => 'Atrás';

  @override
  String get dvrCancelSuccess => 'Grabación cancelada';

  @override
  String get dvrCancelFailed => 'No se pudo cancelar la grabación';

  @override
  String get dvrDeleteTitle => '¿Eliminar grabación?';

  @override
  String get dvrDeleteMessage => 'Esta grabación se eliminará permanentemente.';

  @override
  String get dvrDeleteDismiss => 'Mantener';

  @override
  String get dvrDeleteConfirm => 'Eliminar grabación';

  @override
  String get dvrDeleteSuccess => 'Grabación eliminada';

  @override
  String get dvrDeleteFailed => 'No se pudo eliminar la grabación';

  @override
  String get liveTvStopRecording => 'Detener grabación';

  @override
  String get playerEnterFullscreen => 'Pantalla completa';

  @override
  String get playerExitFullscreen => 'Salir de pantalla completa';

  @override
  String get playerMinimize => 'Minimizar';

  @override
  String get playerExpand => 'Ampliar';

  @override
  String get playerSeekUnavailableTranscoding =>
      'No se puede avanzar ni retroceder durante la transcodificación';

  @override
  String get playerRecordNowTooltip => 'Grabar programa actual';

  @override
  String get playerStopRecordingTooltip => 'Detener grabación';

  @override
  String get dvrMoreActions => 'Más acciones';

  @override
  String get dvrPlay => 'Reproducir';

  @override
  String get dvrSelect => 'Seleccionar';

  @override
  String get dvrStop => 'Detener';

  @override
  String get dvrStatusRecording => 'Grabando';

  @override
  String get dvrStatusScheduled => 'Programada';

  @override
  String get dvrStatusFailed => 'Fallida';

  @override
  String get dvrExitSelection => 'Salir de la selección';

  @override
  String dvrSelectedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count elementos seleccionados',
      one: '1 elemento seleccionado',
      zero: 'Ningún elemento seleccionado',
    );
    return '$_temp0';
  }

  @override
  String get dvrStorageTitle => 'Almacenamiento DVR';

  @override
  String get dvrStorageUnlimited => 'Ilimitado';

  @override
  String dvrStorageUsedUnlimited(String used) {
    return '$used utilizado';
  }

  @override
  String dvrStorageUsedWithQuota(String used, String quota) {
    return '$used de $quota utilizado';
  }

  @override
  String dvrStorageRecordingCount(int count) {
    return '$count grabaciones';
  }

  @override
  String get dvrSeriesChannel => 'Canal';

  @override
  String get dvrSeriesStartEarly => 'Iniciar antes';

  @override
  String get dvrSeriesUseDefault => 'Predeterminado';

  @override
  String dvrEpisodeCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count episodios',
      one: '1 episodio',
    );
    return '$_temp0';
  }

  @override
  String get dvrDeleteSeriesRule => 'Eliminar regla';

  @override
  String get dvrEditSeriesRule => 'Editar regla';

  @override
  String get dvrUpdateSeriesRuleFailed =>
      'No se pudo actualizar la regla de serie';

  @override
  String get dvrSeriesSave => 'Guardar';

  @override
  String get dvrSeriesSecondsSuffix => 'seg';

  @override
  String get dvrSeriesMode => 'Modo de serie';

  @override
  String get dvrUpdateSeriesRuleSuccess => 'Regla de serie actualizada';

  @override
  String get dvrSeriesModeAll => 'Todos los episodios';

  @override
  String get dvrSeriesMatchModeStartsWith => 'Comienza con';

  @override
  String get dvrDeleteSeriesRuleConfirm => '¿Eliminar esta regla de serie?';

  @override
  String get dvrSeriesCancel => 'Cancelar';

  @override
  String get dvrDeleteSeriesRuleSuccess => 'Regla de serie eliminada';

  @override
  String get dvrSeriesRulesTitle => 'Reglas';

  @override
  String get dvrSeriesMatchModeContains => 'Contiene';

  @override
  String get dvrSeriesMatchModeExact => 'Exacto';

  @override
  String get dvrSeriesModeUseDefault => 'Predeterminado';

  @override
  String get dvrSeriesModeNewFlag => 'Solo nuevos';

  @override
  String get dvrDeleteSeriesRuleFailed =>
      'No se pudo eliminar la regla de serie';

  @override
  String get dvrSeriesKeepLast => 'Mantener última';

  @override
  String get dvrSeriesModeUniqueSe => 'S-E único';

  @override
  String get dvrSeriesAnyChannel => 'Cualquier canal';

  @override
  String get dvrSeriesMatchMode => 'Modo de coincidencia';

  @override
  String get dvrSeriesEndLate => 'Terminar tarde';

  @override
  String get dvrSeriesOptions => 'Opciones';

  @override
  String dvrSeriesOptionsFor(String title) {
    return 'Opciones: $title';
  }

  @override
  String get dvrSeriesAllEpisodesWarning =>
      'Grabar todos los episodios en cualquier canal puede crear duplicados — usa Solo nuevos o S-E único para desduplicar.';

  @override
  String get dvrSeriesRulesEmpty => 'No hay reglas de series';

  @override
  String get dvrSeriesPriority => 'Prioridad';

  @override
  String get epgRecordSeries => 'Grabar serie';

  @override
  String epgRecordSeriesSuccess(String title) {
    return 'Grabación de serie configurada para $title';
  }

  @override
  String get epgRecordSeriesFailed =>
      'No se pudo configurar la grabación de la serie';

  @override
  String get epgRecordSeriesDuplicate =>
      'La grabación de la serie ya está configurada';

  @override
  String get navShows => 'Shows';

  @override
  String get showAiringNext => 'Próxima emisión';

  @override
  String get showAiringNone => 'No hay episodios próximos en la EPG';

  @override
  String showChannelCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count canales',
      one: '1 canal',
    );
    return '$_temp0';
  }

  @override
  String get showDeleteRule => 'Eliminar regla de serie';

  @override
  String showDeleteRuleConfirm(String title) {
    return '¿Eliminar la regla de serie para $title? Los episodios futuros no se grabarán. Las grabaciones ya realizadas no se eliminarán.';
  }

  @override
  String get showSeriesRuleActive => 'Regla de serie activa';

  @override
  String get showScheduled => 'Programada';

  @override
  String showBatchRecord(int count) {
    return 'Grabar ($count)';
  }

  @override
  String showBatchScheduleSummary(int scheduled, int failed) {
    String _temp0 = intl.Intl.pluralLogic(
      scheduled,
      locale: localeName,
      other: 'Se programaron $scheduled episodios',
      one: 'Se programó 1 episodio',
    );
    String _temp1 = intl.Intl.pluralLogic(
      failed,
      locale: localeName,
      other: 'Fallaron $failed.',
      one: 'Falló 1.',
      zero: 'Todos exitosos.',
    );
    return '$_temp0. $_temp1';
  }

  @override
  String showBatchScheduleFailures(String titles) {
    return 'Fallaron: $titles';
  }

  @override
  String get showDetailTitle => 'Detalles del show';

  @override
  String showEpisodesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count episodios',
      one: '1 episodio',
    );
    return '$_temp0';
  }

  @override
  String get showRecordSeries => 'Grabar serie';

  @override
  String showRecordSeriesConfirm(String title, String channel) {
    return '¿Grabar cada episodio de $title en $channel?';
  }

  @override
  String showRecordSeriesFailed(String title) {
    return 'No se pudo configurar la grabación de la serie para $title';
  }

  @override
  String showRecordSeriesSuccess(String title) {
    return 'Grabación de serie configurada para $title';
  }

  @override
  String showRecordSeriesDuplicate(String title) {
    return 'La grabación de la serie ya está configurada para $title';
  }

  @override
  String get showsError => 'No se pudieron buscar shows';

  @override
  String get showsNoResults => 'Ningún show coincide con tu búsqueda';

  @override
  String get showsSearchError => 'Búsqueda fallida';

  @override
  String get showsSearchHint => 'Buscar shows por título';

  @override
  String get showsTitle => 'Shows';

  @override
  String showNotFound(String title) {
    return 'Show «$title» no encontrado';
  }

  @override
  String get settingsView => 'Vista';

  @override
  String get mediaBrowseTab => 'Explorar';

  @override
  String get settingsMediaBrowseLayout => 'Diseño de cine y series';

  @override
  String get settingsMediaBrowseLayoutList => 'Lista de categorías';

  @override
  String get settingsMediaBrowseLayoutRows => 'Filas por categoría';

  @override
  String get settingsPosterSize => 'Tamaño de los pósteres';

  @override
  String get settingsPosterSizeLarge => 'Grande';

  @override
  String get settingsPosterSizeNormal => 'Normal';

  @override
  String get settingsPosterSizeCompact => 'Compacto';

  @override
  String get settingsLiveTvLayout => 'Diseño de TV en vivo';

  @override
  String get settingsLiveTvLayoutList => 'Lista';

  @override
  String get settingsLiveTvLayoutGrid => 'Cuadrícula';

  @override
  String get settingsLiveTvLayoutTimeline => 'Línea temporal';

  @override
  String get settingsLiveTvChannelColumn => 'Columna de canales';

  @override
  String get settingsLiveTvChannelColumnLogoTitle => 'Logo + Título';

  @override
  String get settingsLiveTvChannelColumnLogoOnly => 'Solo logo';

  @override
  String get settingsLiveTvChannelColumnTitleOnly => 'Solo título';

  @override
  String get settingsEpgStartView => 'La guía empieza a las';

  @override
  String get settingsEpgStartViewCurrentTime => 'Hora actual';

  @override
  String get settingsEpgStartViewPrimeTime => 'Horario estelar';

  @override
  String get settingsEpgPreviewPlayback =>
      'Reproducción en la vista previa de la guía';

  @override
  String get settingsEpgPreviewPlaybackOff => 'Desactivada';

  @override
  String get settingsEpgPreviewPlaybackPauseToPlay => 'Reproducir al detenerse';

  @override
  String get settingsEpgPreviewPlaybackClickToPreview =>
      'Pulsar OK para previsualizar';

  @override
  String get settingsGuideSyncIndicator =>
      'Progreso de sincronización de la guía';

  @override
  String get settingsGuideSyncIndicatorFull => 'Notificación completa';

  @override
  String get settingsGuideSyncIndicatorCompact => 'Compacto';

  @override
  String get settingsGuideSyncIndicatorOff => 'Desactivado';

  @override
  String get settingsEpgPreviewDelay => 'Retraso de la vista previa';

  @override
  String settingsEpgPreviewDelaySeconds(int count) {
    return '$count segundos';
  }

  @override
  String get settingsFilterPersistence => 'Persistencia del filtro';

  @override
  String get settingsFilterPersistenceRemember => 'Recordar';

  @override
  String get settingsFilterPersistenceReset => 'Restablecer cada vez';

  @override
  String get vodSortDialogTitle => 'Ordenar películas por';

  @override
  String get seriesSortDialogTitle => 'Ordenar series por';

  @override
  String get mediaSortDefault => 'Predeterminado';

  @override
  String get mediaSortRating => 'Calificación';

  @override
  String get mediaSortReleaseDateNewest => 'Más recientes primero';

  @override
  String get mediaSortReleaseDateOldest => 'Más antiguos primero';

  @override
  String get mediaSortTitleAsc => 'Título (A-Z)';

  @override
  String get mediaSortTitleDesc => 'Título (Z-A)';

  @override
  String get mediaSortFavoritesFirst => 'Favoritos primero';

  @override
  String get liveTvSortDialogTitle => 'Ordenar canales por';

  @override
  String get channelSortPlaylistOrder => 'Orden de la lista';

  @override
  String get channelSortChannelNumber => 'Número de canal';

  @override
  String get channelSortAlphabeticalAsc => 'Alfabético (A-Z)';

  @override
  String get channelSortAlphabeticalDesc => 'Alfabético (Z-A)';

  @override
  String get settingsDefaultStartPage => 'Página de inicio predeterminada';

  @override
  String get settingsHomeScreenStyle => 'Pantalla de inicio';

  @override
  String get settingsHomeScreenStyleSimplified => 'Simplificada';

  @override
  String get settingsHomeScreenStyleRich => 'Spotlight';

  @override
  String get settingsMobileHomeSpotlight => 'Destacados en Inicio';

  @override
  String get settingsMobileHomeSpotlightSubtitle =>
      'Desliza entre títulos destacados en la parte superior de Inicio';

  @override
  String get settingsSectionPlayer => 'Reproductor';

  @override
  String get settingsVodPlayer => 'Reproductor de películas y series';

  @override
  String get settingsVodPlayerExoPlayerFirst => 'Probar ExoPlayer primero';

  @override
  String get settingsVodPlayerMpv => 'Usar mpv';

  @override
  String get settingsHdrMode => 'Modo HDR';

  @override
  String get settingsHdrModeHint =>
      'Permite que los vídeos HDR cambien la pantalla al modo HDR. Solo Windows y Linux.';

  @override
  String get settingsMatchRefreshRate => 'Ajustar frecuencia de actualización';

  @override
  String get settingsMatchRefreshRateHint =>
      'Cambia la pantalla a la frecuencia de fotogramas del vídeo al iniciar la reproducción. La pantalla puede parpadear o quedarse en negro un instante.';

  @override
  String get settingsDeinterlace => 'Desentrelazar vídeo';

  @override
  String get settingsDeinterlaceHint =>
      'Suaviza las líneas de peine en los canales entrelazados (como 1080i y 576i). Usa más CPU.';

  @override
  String get settingsSurroundSound => 'Sonido envolvente (HDMI 5.1)';

  @override
  String get settingsSurroundSoundHint =>
      'Emite hasta 5.1 canales a un receptor envolvente conectado por HDMI. Se aplica a partir de la siguiente reproducción.';

  @override
  String get settingsAudioPassthrough => 'Paso directo de Dolby Digital y DTS';

  @override
  String get settingsAudioPassthroughHint =>
      'Envía Dolby Digital y DTS al receptor sin decodificar. El receptor controla entonces el volumen y los demás formatos se siguen reproduciendo como PCM. Desactívalo si no oyes sonido.';

  @override
  String get settingsHideOverlayOnStart =>
      'Ocultar la superposición del reproductor al iniciar';

  @override
  String get settingsHideOverlayOnStartHint =>
      'Las transmisiones se abren solo con la imagen, sin los controles ni la información del canal. Pulsa cualquier botón o toca la pantalla para mostrarlos.';

  @override
  String get settingsBackMinimizesPlayer => 'Atrás minimiza el reproductor';

  @override
  String get settingsBackMinimizesPlayerHint =>
      'Atrás reduce la reproducción a una ventana flotante para que puedas seguir navegando, en lugar de detenerla. Cierra la ventana flotante para detenerla.';

  @override
  String get settingsLiveUpDownKeys => 'Arriba y abajo en televisión en vivo';

  @override
  String get settingsLiveUpDownKeysShowControls => 'Mostrar los controles';

  @override
  String get settingsLiveUpDownKeysChangeChannel =>
      'Cambiar de canal (arriba para el siguiente)';

  @override
  String get settingsLiveUpDownKeysChangeChannelReversed =>
      'Cambiar de canal (abajo para el siguiente)';

  @override
  String get settingsBackgroundAudio => 'Audio en segundo plano';

  @override
  String get settingsBackgroundAudioHint =>
      'Sigue reproduciendo el audio, con controles en la pantalla de bloqueo y en las notificaciones, al salir de la app o bloquear la pantalla.';

  @override
  String get settingsPrebufferLive =>
      'Almacenar en búfer las transmisiones en vivo antes de reproducir';

  @override
  String get settingsPrebufferLiveHint =>
      'Espera unos segundos de vídeo antes de que un canal empiece a moverse, para que las transmisiones que llegan de forma irregular dejen de pausarse para cargar. Los cambios de canal tardan unos segundos más.';

  @override
  String get settingsNavigationSound => 'Sonido de navegación';

  @override
  String get settingsNavigationSoundHint =>
      'Reproduce un sonido de clic al mover el foco con el control remoto o el teclado.';

  @override
  String get settingsToggleOn => 'Activado';

  @override
  String get settingsToggleOff => 'Desactivado';

  @override
  String get settingsOptimizeFor => 'Optimizar para';

  @override
  String get settingsOptimizeForQuality => 'Calidad';

  @override
  String get settingsOptimizeForQualityHint =>
      'Imágenes más nítidas, mayor uso de memoria.';

  @override
  String get settingsOptimizeForSpeed => 'Velocidad';

  @override
  String get settingsOptimizeForSpeedHint =>
      'Carga más rápida, menor calidad de imagen.';

  @override
  String get settingsFontSize => 'Tamaño de pantalla';

  @override
  String get settingsFontSizeVerySmall => 'Muy pequeño';

  @override
  String get settingsFontSizeSmall => 'Pequeño';

  @override
  String get settingsFontSizeNormal => 'Normal';

  @override
  String get settingsFontSizeLarge => 'Grande';

  @override
  String get settingsFontSizeVeryLarge => 'Muy grande';

  @override
  String get settingsColorTheme => 'Tema de color';

  @override
  String get settingsColorThemePreview => 'Vista previa';

  @override
  String get settingsColorThemePresets => 'Predefinidos';

  @override
  String get settingsColorThemeTv => 'M3U TV';

  @override
  String get settingsColorThemeEditor => 'M3U Editor';

  @override
  String get settingsColorThemeProxy => 'M3U Proxy';

  @override
  String get settingsColorThemeOled => 'Negro OLED';

  @override
  String get settingsColorThemeDracula => 'Drácula';

  @override
  String get settingsColorThemeCyberpunk => 'Cyberpunk';

  @override
  String get settingsColorPrimary => 'Primario';

  @override
  String get settingsColorIcons => 'Iconos';

  @override
  String get settingsColorSecondary => 'Secundario';

  @override
  String get settingsColorSelected => 'Seleccionado';

  @override
  String get settingsColorSurface => 'Superficie';

  @override
  String get settingsColorCard => 'Tarjeta';

  @override
  String get personDetailsFilmography => 'Filmografía';

  @override
  String get personDetailsBioUnavailable => 'No hay biografía disponible.';

  @override
  String get personDetailsEmpty => 'No hay filmografía disponible.';

  @override
  String get personDetailsError =>
      'No se pudo cargar la filmografía de este actor.';

  @override
  String get personDetailsFilterInLibrary => 'En la biblioteca';

  @override
  String get personDetailsNoLibraryMatches =>
      'Nada de la filmografía de este actor está en tu biblioteca.';

  @override
  String get settingsLogsDiagnostics => 'Registros y diagnóstico';

  @override
  String get settingsLogsDiagnosticsSubtitle =>
      'Detalles del dispositivo y registros de esta sesión, para solucionar problemas';

  @override
  String get settingsPlaybackDiagnostics =>
      'Mostrar diagnóstico de reproducción';

  @override
  String get settingsPlaybackDiagnosticsHint =>
      'Muestra en los controles el reproductor activo y por qué cambió, para resolver problemas.';

  @override
  String get diagnosticsUpload => 'Subir al servidor';

  @override
  String get diagnosticsRefresh => 'Actualizar';

  @override
  String get diagnosticsClear => 'Borrar registros';

  @override
  String get diagnosticsUploading => 'Subiendo registros...';

  @override
  String diagnosticsUploaded(int id) {
    return 'Registros subidos (#$id). Un administrador puede verlos en m3u-editor en Dispositivos > Dispositivos registrados.';
  }

  @override
  String diagnosticsUploadFailed(String error) {
    return 'No se pudieron subir los registros: $error';
  }

  @override
  String get diagnosticsNotConnected =>
      'Conéctate a un servidor para subir los registros.';

  @override
  String get diagnosticsDeviceHeading => 'Dispositivo';

  @override
  String diagnosticsLogsHeading(int count) {
    return 'Registros ($count)';
  }

  @override
  String get diagnosticsNoLogs => 'Aún no hay nada registrado en esta sesión.';

  @override
  String get trailerButton => 'Tráiler';

  @override
  String trailerSeasonButton(int season) {
    return 'Tráiler de la temporada $season';
  }

  @override
  String get trailerWatch => 'Ver tráiler';

  @override
  String get mediaSortRecentlyAdded => 'Añadido recientemente';

  @override
  String get mediaSortRecentlyUpdated => 'Actualizado recientemente';

  @override
  String get playerTrackAudio => 'Audio';

  @override
  String get playerTrackSubtitles => 'Subtítulos';

  @override
  String get playerTrackAudioTitle => 'Pista de audio';

  @override
  String get playerTrackSubtitleTitle => 'Pista de subtítulos';

  @override
  String get playerTrackAudioDisabled => 'Desactivar';

  @override
  String get playerTrackSubtitlesOff => 'Desactivados';

  @override
  String get playerOnlineSubtitlesSearch => 'Buscar en línea';

  @override
  String get playerOnlineSubtitlesTitle => 'Subtítulos en línea';

  @override
  String get playerOnlineSubtitlesSearching => 'Buscando subtítulos…';

  @override
  String get playerOnlineSubtitlesLoading => 'Cargando subtítulo…';

  @override
  String get playerOnlineSubtitlesEmpty =>
      'No se encontraron subtítulos para este título.';

  @override
  String get playerOnlineSubtitlesFailed =>
      'No se pudieron cargar los subtítulos. Comprueba tu conexión e inténtalo de nuevo.';

  @override
  String get playerOnlineSubtitlesRetry => 'Reintentar';

  @override
  String get playerOnlineSubtitlesAllLanguages => 'Todos los idiomas';

  @override
  String get settingsOnlineSubtitles => 'Subtítulos en línea';

  @override
  String get settingsOnlineSubtitlesSubtitle =>
      'Busca subtítulos para películas y episodios desde el menú de subtítulos del reproductor.';

  @override
  String get settingsOnlineSubtitlesAddress => 'Fuente de subtítulos';

  @override
  String get settingsOnlineSubtitlesAddressHint =>
      'Dirección del complemento de subtítulos de Stremio';

  @override
  String get settingsOnlineSubtitlesAddressInvalid =>
      'Introduce una dirección http o https válida.';

  @override
  String get settingsOnlineSubtitlesUseDefault => 'Usar predeterminado';

  @override
  String get playerHdrOn => 'HDR activado';

  @override
  String get playerHdrOff => 'HDR desactivado';

  @override
  String get playerStartOver => 'Empezar de nuevo';

  @override
  String get playerDiagBackend => 'Motor';

  @override
  String get playerDiagFallback => 'Alternativa';

  @override
  String get playerDiagCodec => 'Códec';

  @override
  String get playerDiagTranscode => 'Transcodificación';

  @override
  String get playerDiagCleanup => 'Limpieza';

  @override
  String get metaWriter => 'Guion';

  @override
  String get mediaClearSearch => 'Borrar búsqueda';

  @override
  String seriesEpisodesLoadFailed(String error) {
    return 'No se pudieron cargar los episodios: $error';
  }

  @override
  String get seriesNoEpisodes => 'No hay episodios disponibles';

  @override
  String get settingsConnecting => 'Conectando...';

  @override
  String get favoritesNoChannels => 'No hay canales favoritos';

  @override
  String get favoritesNoMovies => 'No hay películas favoritas';

  @override
  String get favoritesNoSeries => 'No hay series favoritas';

  @override
  String get seriesLoadFailed => 'No se pudieron cargar las series';

  @override
  String get vodLoadFailed => 'No se pudieron cargar las películas';

  @override
  String get vodNoSynopsis => 'No hay sinopsis disponible.';

  @override
  String get settingsConnectionFailed =>
      'Error de conexión. Comprueba tus credenciales.';

  @override
  String get settingsConnectingSubtitle =>
      'Espera mientras nos conectamos a tu servicio';

  @override
  String get settingsCreateViewerFailed =>
      'No se pudo crear el espectador. Inténtalo de nuevo.';

  @override
  String get searchNoResults => 'No se encontraron resultados';

  @override
  String get playerLoadTimedOut =>
      'Se agotó el tiempo de carga del stream. Es posible que el servidor no esté disponible o que la URL del stream no sea válida.';

  @override
  String get playerErrorTitle => 'Error de reproducción';

  @override
  String get navSports => 'Deportes';

  @override
  String get sportsScopeAll => 'Todas las ligas';

  @override
  String get sportsScopeMyTeams => 'Mis equipos';

  @override
  String get sportsSearchHint => 'Buscar equipos';

  @override
  String get sportsLeaguesButton => 'Ligas';

  @override
  String get sportsLeaguesTitle => 'Mostrar ligas';

  @override
  String sportsLeaguesShownCount(int shown, int total) {
    return '$shown de $total visibles';
  }

  @override
  String get sportsDone => 'Listo';

  @override
  String get sportsLiveNow => 'En directo';

  @override
  String get sportsLiveBadge => 'EN VIVO';

  @override
  String get sportsFinal => 'Final';

  @override
  String get sportsPostponed => 'Aplazado';

  @override
  String get sportsNoGames => 'No hay partidos este día';

  @override
  String get sportsNoLeagues =>
      'No hay ligas seleccionadas. Elige algunas en Ligas.';

  @override
  String get sportsMyTeamsEmpty =>
      'Aún no sigues a ningún equipo. Usa Equipos para elegirlos, o mantén pulsado un partido.';

  @override
  String get sportsMyTeamsNoGames => 'Ninguno de tus equipos juega este día';

  @override
  String sportsChannelCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count canales',
      one: '1 canal',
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
  String get sportsNoChannel => 'Sin canal';

  @override
  String get sportsEventChannel => 'Canal del evento';

  @override
  String get sportsWatch => 'Ver';

  @override
  String get sportsViewDetails => 'Detalles del partido';

  @override
  String get sportsDetailsTitle => 'Partido';

  @override
  String get sportsFollow => 'Seguir';

  @override
  String get sportsFollowing => 'Siguiendo';

  @override
  String get sportsDetailsOnYourChannels => 'En tus canales';

  @override
  String get sportsDetailsLoadFailed =>
      'No se pudieron cargar los detalles del partido. Se reintentará en breve.';

  @override
  String get sportsDetailsUnavailable =>
      'Todavía no hay más detalles de este partido.';

  @override
  String get sportsDetailsLineScore => 'Marcador por periodo';

  @override
  String get sportsDetailsTotalShort => 'T';

  @override
  String get sportsDetailsEvents => 'Momentos clave';

  @override
  String get sportsDetailsStats => 'Estadísticas de equipo';

  @override
  String get sportsDetailsSeasonStats => 'Estadísticas de la temporada';

  @override
  String get sportsDetailsLeaders => 'Mejores jugadores';

  @override
  String get sportsDetailsSeasonLeaders => 'Líderes de la temporada';

  @override
  String get sportsDetailsInfo => 'Información del partido';

  @override
  String get sportsDetailsStart => 'Hora de inicio';

  @override
  String get sportsDetailsVenue => 'Estadio';

  @override
  String get sportsDetailsAttendance => 'Asistencia';

  @override
  String get sportsDetailsOfficials => 'Árbitros';

  @override
  String get sportsDetailsSeries => 'Serie';

  @override
  String get sportsDetailsBroadcast => 'Emisión';

  @override
  String sportsFollowTeam(String team) {
    return 'Seguir a $team';
  }

  @override
  String sportsUnfollowTeam(String team) {
    return 'Dejar de seguir a $team';
  }

  @override
  String sportsFollowingTeam(String team) {
    return 'Siguiendo a $team';
  }

  @override
  String sportsUnfollowedTeam(String team) {
    return 'Has dejado de seguir a $team';
  }

  @override
  String sportsAddedToMultiview(String channel) {
    return '$channel añadido a Multiview';
  }

  @override
  String sportsFixtureAt(String away, String home) {
    return '$away en $home';
  }

  @override
  String sportsFixtureVs(String home, String away) {
    return '$home vs $away';
  }

  @override
  String get sportsUnavailable =>
      'Deportes no está activado en este servidor. Un administrador puede activarlo en M3U Editor en Ajustes > Integraciones > Deportes.';

  @override
  String get sportsLoadFailed =>
      'No se pudieron cargar los partidos. Se reintentará en breve.';

  @override
  String get sportsTeamsButton => 'Equipos';

  @override
  String get sportsTeamsTitle => 'Elige tus equipos';

  @override
  String get sportsTeamsLoadFailed =>
      'No se pudieron cargar los equipos. Vuelve a elegir la liga para reintentarlo.';

  @override
  String get sportsNoTeams => 'No se encontraron equipos';

  @override
  String get homeAioStreamsBrowse => 'Explora tus catálogos de AIOStreams';

  @override
  String get homeRequestsBrowse => 'Busca y solicita películas y series';

  @override
  String get settingsNavLayout => 'Navegación e Inicio';

  @override
  String get settingsNavLayoutSubtitle =>
      'Reordena u oculta secciones en la navegación y en Inicio';

  @override
  String get settingsManagedByServer =>
      'Gestionado por tu servidor. Pide a tu administrador que lo cambie.';

  @override
  String get settingsNavLayoutHintRemote =>
      'Pulsa OK en una fila para seleccionarla, muévela con Arriba y Abajo, y pulsa OK para soltarla. Atrás cancela.';

  @override
  String get settingsNavLayoutHintTouch =>
      'Arrastra una fila por su asa para moverla.';

  @override
  String get settingsNavLayoutPinned =>
      'Inicio y Buscar permanecen arriba, Notificaciones y Ajustes permanecen abajo, y Continuar viendo permanece primero en Inicio.';

  @override
  String get settingsNavLayoutColumnNav => 'Nav';

  @override
  String get settingsNavLayoutReset => 'Restablecer valores';

  @override
  String get settingsNavLayoutResetMessage =>
      'Esto restaura el orden y la visibilidad originales de estas secciones.';

  @override
  String get settingsNavLayoutResetConfirm => 'Restablecer';

  @override
  String get dvrStatusProcessing => 'Procesando';

  @override
  String get dvrStatusCompleted => 'Completada';

  @override
  String get dvrStatusCancelled => 'Cancelada';

  @override
  String get dvrFilterAll => 'Todas';

  @override
  String dvrFilterWithCount(String label, int count) {
    return '$label ($count)';
  }

  @override
  String get dvrFilterEmpty => 'Ninguna grabación coincide con este filtro';

  @override
  String dvrSortButton(String option) {
    return 'Ordenar: $option';
  }

  @override
  String get dvrSortDialogTitle => 'Ordenar grabaciones';

  @override
  String get dvrSortNewest => 'Más recientes primero';

  @override
  String get dvrSortOldest => 'Más antiguas primero';

  @override
  String get dvrSortTitle => 'Título (A-Z)';

  @override
  String get dvrLoadError =>
      'No se pudieron cargar tus grabaciones. El servidor devolvió un error.';

  @override
  String get dvrLoadOffline =>
      'No se puede conectar con tu servidor. Comprueba tu conexión e inténtalo de nuevo.';

  @override
  String get dvrLoadPartial =>
      'No se pudieron cargar algunas grabaciones antiguas.';

  @override
  String get dvrLoadRefreshFailed =>
      'No se pudieron actualizar tus grabaciones. Se muestra la última lista cargada.';

  @override
  String get dvrRetry => 'Reintentar';

  @override
  String get requestsProviderHeading => 'Solicitar a';

  @override
  String get playerAudioSync => 'Sincronización de audio';

  @override
  String get playerSubtitleSync => 'Sincronización de subtítulos';

  @override
  String playerSyncRow(String label, String value) {
    return '$label: $value';
  }

  @override
  String playerSyncMilliseconds(String value) {
    return '$value ms';
  }

  @override
  String playerSyncSeconds(String value) {
    return '$value s';
  }

  @override
  String get playerSyncReset => 'Restablecer';

  @override
  String get playerSyncDone => 'Listo';

  @override
  String get playerAudioSyncHint =>
      'Más retrasa el audio, menos lo adelanta. Se guarda para este canal o título.';

  @override
  String get playerSubtitleSyncHint =>
      'Más retrasa los subtítulos, menos los adelanta. Se guarda para este canal o título.';

  @override
  String get carPlayFavorites => 'Favoritos';

  @override
  String get carPlayNoFavorites => 'Aún no hay canales favoritos';

  @override
  String get carPlayNoFavoritesHint =>
      'Marca canales como favoritos en M3U TV en tu iPhone para verlos aquí.';

  @override
  String get carPlaySignInHint =>
      'Abre M3U TV en tu iPhone para iniciar sesión.';

  @override
  String get homeSpotlightMoreInfo => 'Más info';

  @override
  String get subtitleStyleTitle => 'Estilo de subtítulos';

  @override
  String get settingsSubtitleStyleSubtitle =>
      'Tamaño, color, borde, fondo y posición';

  @override
  String get subtitleStyleSize => 'Tamaño';

  @override
  String get subtitleStyleTextColor => 'Color del texto';

  @override
  String get subtitleStyleTextOpacity => 'Opacidad del texto';

  @override
  String get subtitleStyleWeight => 'Grosor';

  @override
  String get subtitleStyleWeightRegular => 'Normal';

  @override
  String get subtitleStyleWeightBold => 'Negrita';

  @override
  String get subtitleStyleEdge => 'Borde';

  @override
  String get subtitleStyleEdgeOutline => 'Contorno';

  @override
  String get subtitleStyleEdgeShadow => 'Sombra';

  @override
  String get subtitleStyleEdgeNone => 'Ninguno';

  @override
  String get subtitleStyleBackground => 'Fondo';

  @override
  String get subtitleStyleBackgroundOff => 'No';

  @override
  String get subtitleStyleBackgroundColor => 'Color del fondo';

  @override
  String get subtitleStylePosition => 'Posición';

  @override
  String get subtitleStylePositionDefault => 'Predeterminada';

  @override
  String get subtitleStyleColorWhite => 'Blanco';

  @override
  String get subtitleStyleColorYellow => 'Amarillo';

  @override
  String get subtitleStyleColorCyan => 'Cian';

  @override
  String get subtitleStyleColorGreen => 'Verde';

  @override
  String get subtitleStyleColorBlack => 'Negro';

  @override
  String get subtitleStyleColorGray => 'Gris';

  @override
  String get subtitleStyleReset => 'Restablecer';

  @override
  String get subtitleStyleDone => 'Listo';

  @override
  String get subtitleStyleHint =>
      'Para subtítulos de texto. Los subtítulos con estilo propio (ASS) conservan su aspecto y solo toman el tamaño. Restablecer vuelve al aspecto propio del reproductor.';

  @override
  String get subtitleStylePreviewSample => 'Así se verán tus subtítulos.';

  @override
  String subtitleStylePercent(int percent) {
    return '$percent %';
  }

  @override
  String subtitleStylePositionRaised(int percent) {
    return '+$percent %';
  }

  @override
  String get subtitleStyleColorLightGray => 'Gris claro';

  @override
  String get subtitleStyleColorDarkGray => 'Gris oscuro';

  @override
  String get subtitleStyleColorOrange => 'Naranja';

  @override
  String get subtitleStyleColorRed => 'Rojo';

  @override
  String get subtitleStyleColorMagenta => 'Magenta';

  @override
  String get subtitleStyleColorBlue => 'Azul';
}
