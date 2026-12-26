export class HoboConstants {
  static readonly PREF_NAME: string = 'hobo';
  static readonly KEY_SESSION: string = 'session';
  static readonly KEY_ACCOUNTS: string = 'accounts';
  static readonly KEY_VISITOR: string = 'visitor';
  static readonly KEY_THEME_MODE: string = 'themeMode';
  static readonly KEY_SETTINGS: string = 'settings';
  static readonly KEY_SEARCH_HISTORY: string = 'searchHistory';
  static readonly KEY_BROWSE_HISTORY: string = 'browseHistory';
  static readonly KEY_REMARKS: string = 'remarks';
  static readonly KEY_FOLLOW_TAGS: string = 'followTags';
  static readonly KEY_LAST_NOTICE: string = 'lastNoticeId';

  static readonly THEME_SYSTEM: string = 'system';
  static readonly THEME_LIGHT: string = 'light';
  static readonly THEME_DARK: string = 'dark';

  static readonly DOMAIN_WEIBO_CN: string = '.weibo.cn';
  static readonly DOMAIN_WEIBO_COM: string = '.weibo.com';
  static readonly DOMAIN_PASSPORT: string = 'passport.weibo.cn';

  static readonly MOBILE_UA: string =
    'Mozilla/5.0 (Linux; Android 13; MI 9) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0 Mobile Safari/537.36';
  static readonly DESKTOP_UA: string =
    'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36';

  static readonly PAGE_SIZE: number = 20;
  static readonly CONNECT_TIMEOUT: number = 15000;
  static readonly READ_TIMEOUT: number = 25000;
}
