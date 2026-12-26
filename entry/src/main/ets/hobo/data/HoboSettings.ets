import { HoboStore } from './HoboStore';

export class HoboSettings {
  schemaVersion: number = 2;
  themeMode: string = 'system';
  palette: string = 'orange';
  hue: number = 32;
  saturation: number = 100;
  brightness: number = 100;
  glassLevel: number = 1;
  bottomGlass: boolean = false;
  waterfallMode: boolean = false;
  blur: number = 20;
  opacity: number = 82;
  cornerScale: number = 100;
  bodyScale: number = 100;
  repostScale: number = 100;
  commentScale: number = 100;
  floorScale: number = 100;
  visibleTabs: string[] = ['follow', 'recommend', 'circle', 'special', 'favorites', 'nearby'];
  defaultTab: string = 'follow';
  favoriteSync: boolean = true;
  autoHideBars: boolean = true;
  bottomStyle: string = 'floating';
  backgroundUri: string = '';
  backgroundBlur: number = 0;
  tabletMode: string = 'auto';
  notificationEnabled: boolean = true;
  notificationInterval: number = 5;
  nearbyLat: string = '31.2304';
  nearbyLon: string = '121.4737';
  nearbyName: string = '';

  static load(): HoboSettings {
    const raw: string = HoboStore.getSettingsRaw();
    if (raw.length === 0) {
      return new HoboSettings();
    }
    try {
      const parsed: HoboSettings = JSON.parse(raw) as HoboSettings;
      const settings: HoboSettings = new HoboSettings();
      settings.themeMode = parsed.themeMode ?? settings.themeMode;
      settings.palette = parsed.palette ?? settings.palette;
      settings.hue = parsed.hue ?? settings.hue;
      settings.saturation = parsed.saturation ?? settings.saturation;
      settings.brightness = parsed.brightness ?? settings.brightness;
      settings.glassLevel = parsed.glassLevel ?? settings.glassLevel;
      settings.bottomGlass = parsed.bottomGlass ?? settings.bottomGlass;
      settings.waterfallMode = parsed.waterfallMode ?? settings.waterfallMode;
      settings.blur = parsed.blur ?? settings.blur;
      settings.opacity = parsed.opacity ?? settings.opacity;
      settings.cornerScale = parsed.cornerScale ?? settings.cornerScale;
      settings.bodyScale = parsed.bodyScale ?? settings.bodyScale;
      settings.repostScale = parsed.repostScale ?? settings.repostScale;
      settings.commentScale = parsed.commentScale ?? settings.commentScale;
      settings.floorScale = parsed.floorScale ?? settings.floorScale;
      if (parsed.visibleTabs !== undefined && parsed.visibleTabs !== null) {
        settings.visibleTabs = parsed.visibleTabs;
      }
      settings.defaultTab = parsed.defaultTab ?? settings.defaultTab;
      settings.favoriteSync = parsed.favoriteSync ?? settings.favoriteSync;
      settings.autoHideBars = parsed.autoHideBars ?? settings.autoHideBars;
      settings.bottomStyle = parsed.bottomStyle ?? settings.bottomStyle;
      settings.backgroundUri = parsed.backgroundUri ?? settings.backgroundUri;
      settings.backgroundBlur = parsed.backgroundBlur ?? settings.backgroundBlur;
      settings.tabletMode = parsed.tabletMode ?? settings.tabletMode;
      settings.notificationEnabled = parsed.notificationEnabled ?? settings.notificationEnabled;
      settings.notificationInterval = parsed.notificationInterval ?? settings.notificationInterval;
      settings.nearbyLat = parsed.nearbyLat ?? settings.nearbyLat;
      settings.nearbyLon = parsed.nearbyLon ?? settings.nearbyLon;
      settings.nearbyName = parsed.nearbyName ?? settings.nearbyName;
      const storedVersion: number = parsed.schemaVersion ?? 1;
      if (storedVersion < 2) {
        settings.hue = 32;
        settings.saturation = 100;
        settings.brightness = 100;
      }
      return HoboSettings.normalize(settings);
    } catch (error) {
      return new HoboSettings();
    }
  }

  private static normalize(settings: HoboSettings): HoboSettings {
    if (settings.visibleTabs === undefined || settings.visibleTabs === null) {
      settings.visibleTabs = ['follow', 'recommend', 'circle', 'special', 'favorites', 'nearby'];
    }
    if (settings.palette === undefined || settings.palette.length === 0) {
      settings.palette = 'orange';
    }
    if (settings.bottomStyle === undefined || settings.bottomStyle.length === 0) {
      settings.bottomStyle = 'floating';
    }
    if (settings.tabletMode === undefined || settings.tabletMode.length === 0) {
      settings.tabletMode = 'auto';
    }
    return settings;
  }

  async save(): Promise<void> {
    await HoboStore.saveSettingsRaw(JSON.stringify(this));
  }
}
