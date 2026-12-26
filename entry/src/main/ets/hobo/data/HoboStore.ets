import { common } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { HoboConstants } from '../utils/HoboConstants';
import { HoboAccount, HoboSessionData, HoboStatus } from './HoboModels';

const DOMAIN: number = 0x0101;

export class HoboStore {
  private static store: preferences.Preferences | null = null;
  private static session: HoboSessionData = new HoboSessionData();
  private static visitorCookie: string = '';
  private static themeMode: string = HoboConstants.THEME_SYSTEM;
  private static settingsRaw: string = '';

  static async init(context: common.Context): Promise<void> {
    if (HoboStore.store !== null) {
      return;
    }
    const options: preferences.Options = { name: HoboConstants.PREF_NAME };
    const instance: preferences.Preferences = await preferences.getPreferences(context, options);
    HoboStore.store = instance;
    HoboStore.session = await HoboStore.readSession(instance);
    const visitorValue: preferences.ValueType = await instance.get(HoboConstants.KEY_VISITOR, '');
    const themeValue: preferences.ValueType = await instance.get(HoboConstants.KEY_THEME_MODE, HoboConstants.THEME_SYSTEM);
    const settingsValue: preferences.ValueType = await instance.get(HoboConstants.KEY_SETTINGS, '');
    if (typeof visitorValue === 'string') {
      HoboStore.visitorCookie = visitorValue;
    }
    if (typeof themeValue === 'string') {
      HoboStore.themeMode = themeValue;
    }
    if (typeof settingsValue === 'string') {
      HoboStore.settingsRaw = settingsValue;
    }
    hilog.info(DOMAIN, 'HoboStore', 'preferences ready');
  }

  private static async readSession(instance: preferences.Preferences): Promise<HoboSessionData> {
    const rawValue: preferences.ValueType = await instance.get(HoboConstants.KEY_SESSION, '');
    if (typeof rawValue !== 'string' || rawValue.length === 0) {
      return new HoboSessionData();
    }
    try {
      return JSON.parse(rawValue) as HoboSessionData;
    } catch (error) {
      const err: BusinessError = error as BusinessError;
      hilog.warn(DOMAIN, 'HoboStore', 'session parse failed: %{public}s', err.message);
      return new HoboSessionData();
    }
  }

  static isReady(): boolean {
    return HoboStore.store !== null;
  }

  static getSession(): HoboSessionData {
    return HoboStore.session;
  }

  static getVisitorCookie(): string {
    return HoboStore.visitorCookie;
  }

  static getThemeMode(): string {
    return HoboStore.themeMode;
  }

  static getSettingsRaw(): string {
    return HoboStore.settingsRaw;
  }

  static async saveSession(session: HoboSessionData): Promise<void> {
    HoboStore.session = session;
    await HoboStore.putString(HoboConstants.KEY_SESSION, JSON.stringify(session));
  }

  static async clearSession(): Promise<void> {
    HoboStore.session = new HoboSessionData();
    await HoboStore.putString(HoboConstants.KEY_SESSION, '');
  }

  static async saveVisitorCookie(cookie: string): Promise<void> {
    HoboStore.visitorCookie = cookie;
    await HoboStore.putString(HoboConstants.KEY_VISITOR, cookie);
  }

  static async setThemeMode(mode: string): Promise<void> {
    HoboStore.themeMode = mode;
    await HoboStore.putString(HoboConstants.KEY_THEME_MODE, mode);
  }

  static async saveSettingsRaw(raw: string): Promise<void> {
    HoboStore.settingsRaw = raw;
    await HoboStore.putString(HoboConstants.KEY_SETTINGS, raw);
  }

  static async saveAccounts(accounts: HoboAccount[]): Promise<void> {
    await HoboStore.putString(HoboConstants.KEY_ACCOUNTS, JSON.stringify(accounts));
  }

  static async getSearchHistory(): Promise<string[]> {
    if (HoboStore.store === null) {
      return [];
    }
    const rawValue: preferences.ValueType = await HoboStore.store.get(HoboConstants.KEY_SEARCH_HISTORY, '[]');
    if (typeof rawValue !== 'string' || rawValue.length === 0) {
      return [];
    }
    try {
      return JSON.parse(rawValue) as string[];
    } catch (error) {
      return [];
    }
  }

  static async addSearchHistory(keyword: string): Promise<void> {
    const value: string = keyword.trim();
    if (value.length === 0) {
      return;
    }
    const current: string[] = await HoboStore.getSearchHistory();
    const next: string[] = [value];
    for (let index = 0; index < current.length; index++) {
      if (current[index] !== value && next.length < 20) {
        next.push(current[index]);
      }
    }
    await HoboStore.putString(HoboConstants.KEY_SEARCH_HISTORY, JSON.stringify(next));
  }

  static async clearSearchHistory(): Promise<void> {
    await HoboStore.putString(HoboConstants.KEY_SEARCH_HISTORY, '[]');
  }

  private static async getBrowseHistoryRaw(): Promise<string[]> {
    if (HoboStore.store === null) {
      return [];
    }
    const rawValue: preferences.ValueType = await HoboStore.store.get(HoboConstants.KEY_BROWSE_HISTORY, '[]');
    if (typeof rawValue !== 'string' || rawValue.length === 0) {
      return [];
    }
    try {
      return JSON.parse(rawValue) as string[];
    } catch (error) {
      return [];
    }
  }

  static async getBrowseHistory(): Promise<HoboStatus[]> {
    const raws: string[] = await HoboStore.getBrowseHistoryRaw();
    const result: HoboStatus[] = [];
    for (let index = 0; index < raws.length; index++) {
      try {
        result.push(JSON.parse(raws[index]) as HoboStatus);
      } catch (error) {
        continue;
      }
    }
    return result;
  }

  static async addBrowseHistory(status: HoboStatus): Promise<void> {
    if (HoboStore.store === null || status.id.length === 0) {
      return;
    }
    let snapshot: string = '';
    try {
      snapshot = JSON.stringify(status);
    } catch (error) {
      return;
    }
    const raws: string[] = await HoboStore.getBrowseHistoryRaw();
    const next: string[] = [snapshot];
    for (let index = 0; index < raws.length; index++) {
      if (next.length >= 50) {
        break;
      }
      let sameId: boolean = false;
      try {
        const existing: HoboStatus = JSON.parse(raws[index]) as HoboStatus;
        sameId = existing.id === status.id;
      } catch (error) {
        sameId = false;
      }
      if (!sameId) {
        next.push(raws[index]);
      }
    }
    await HoboStore.putString(HoboConstants.KEY_BROWSE_HISTORY, JSON.stringify(next));
  }

  static async clearBrowseHistory(): Promise<void> {
    await HoboStore.putString(HoboConstants.KEY_BROWSE_HISTORY, '[]');
  }

  static async loadLastNoticeId(): Promise<string> {
    if (HoboStore.store === null) {
      return '';
    }
    const value: preferences.ValueType = await HoboStore.store.get(HoboConstants.KEY_LAST_NOTICE, '');
    return typeof value === 'string' ? value : '';
  }

  static async saveLastNoticeId(id: string): Promise<void> {
    await HoboStore.putString(HoboConstants.KEY_LAST_NOTICE, id);
  }

  static async getAccounts(): Promise<HoboAccount[]> {
    if (HoboStore.store === null) {
      return [];
    }
    const rawValue: preferences.ValueType = await HoboStore.store.get(HoboConstants.KEY_ACCOUNTS, '[]');
    if (typeof rawValue !== 'string' || rawValue.length === 0) {
      return [];
    }
    try {
      return JSON.parse(rawValue) as HoboAccount[];
    } catch (error) {
      return [];
    }
  }

  static async loadMyCover(): Promise<string> {
    if (HoboStore.store === null) {
      return '';
    }
    const value: preferences.ValueType = await HoboStore.store.get('hobo_my_cover', '');
    return typeof value === 'string' ? value : '';
  }

  static async saveMyCover(path: string): Promise<void> {
    await HoboStore.putString('hobo_my_cover', path);
  }

  private static async putString(key: string, value: string): Promise<void> {
    if (HoboStore.store === null) {
      return;
    }
    try {
      await HoboStore.store.put(key, value);
      await HoboStore.store.flush();
    } catch (error) {
      const err: BusinessError = error as BusinessError;
      hilog.error(DOMAIN, 'HoboStore', 'put %{public}s failed: %{public}s', key, err.message);
    }
  }
}
