import { HoboApi } from '../api/HoboApi';
import { HoboCookieJar } from '../api/HoboCookieJar';
import { HoboApiError, HoboHttpClient } from '../api/HoboHttpClient';
import { hilog } from '@kit.PerformanceAnalysisKit';
import {
  HoboAccount,
  HoboChatMessage,
  HoboCommentPage,
  HoboConfig,
  HoboFavoriteResult,
  HoboFeedPage,
  HoboGroup,
  HoboHotItem,
  HoboMessage,
  HoboPhotoPage,
  HoboSessionData,
  HoboStatus,
  HoboSuperTopic,
  HoboUser
} from './HoboModels';
import { HoboFavoriteStore } from './HoboFavoriteStore';
import { HoboSession } from './HoboSession';
import { HoboSettings } from './HoboSettings';
import { HoboStore } from './HoboStore';

export class HoboRepo {
  private static stValue: string = '';
  private static stAt: number = 0;
  private static sinkInstalled: boolean = false;
  private static favoritePageIds: Set<string> = new Set<string>();
  private static photoCache: Map<string, HoboPhotoPage> = new Map<string, HoboPhotoPage>();
  private static photoKeys: string[] = [];
  private static readonly PHOTO_CACHE_LIMIT: number = 20;
  private static readonly DOMAIN: number = 0x0105;

  static async restore(): Promise<boolean> {
    const session: HoboSessionData = HoboStore.getSession();
    HoboSession.setVisitor(HoboStore.getVisitorCookie());
    if (session.cookie.length === 0) {
      HoboSession.clear();
      await HoboRepo.enterGuest();
      return false;
    }
    HoboSession.setCurrent(session);
    HoboRepo.installCookieSink();
    try {
      const config: HoboConfig = await HoboApi.getConfig(session.cookie);
      if (!config.login) {
        hilog.warn(HoboRepo.DOMAIN, 'HoboRepo', 'stored session expired');
        await HoboStore.clearSession();
        HoboSession.clear();
        await HoboRepo.enterGuest();
        return false;
      }
    } catch (error) {
      hilog.warn(HoboRepo.DOMAIN, 'HoboRepo', 'session check skipped');
    }
    return true;
  }

  static isAuthExpired(message: string): boolean {
    return message === HoboApi.AUTH_EXPIRED;
  }

  static isTokenStale(message: string): boolean {
    return message.indexOf('请求非法') >= 0 || message.indexOf('100006') >= 0;
  }

  static async loginWithCookie(cookie: string, cookiesTable: Record<string, string> | null = null): Promise<HoboAccount | null> {
    const trimmed: string = cookie.trim();
    if (trimmed.length === 0) {
      return null;
    }
    const config: HoboConfig = await HoboApi.getConfig(trimmed);
    if (!config.login || config.uid.length === 0) {
      return null;
    }
    let user: HoboUser | null = null;
    try {
      user = await HoboApi.profile(config.uid, trimmed);
    } catch (error) {
      user = null;
    }
    let cookies: Record<string, string> = HoboCookieJar.seed(trimmed);
    if (cookiesTable !== null && Object.keys(cookiesTable).length > 0) {
      cookies = cookiesTable;
    }
    const now: number = Date.now();
    const session: HoboSessionData = new HoboSessionData();
    session.cookie = trimmed;
    session.uid = config.uid;
    session.cookies = cookies;
    session.savedAt = now;
    session.heartbeatAt = 0;
    await HoboStore.saveSession(session);
    HoboSession.setCurrent(session);
    HoboRepo.installCookieSink();
    HoboRepo.stValue = config.st;
    HoboRepo.stAt = now;
    const account: HoboAccount = new HoboAccount();
    account.uid = config.uid;
    account.name = user !== null ? user.screenName : '';
    account.avatar = user !== null ? user.avatarLarge : '';
    account.cookie = trimmed;
    account.cookies = cookies;
    const existing: HoboAccount[] = await HoboStore.getAccounts();
    const next: HoboAccount[] = [];
    next.push(account);
    for (let index = 0; index < existing.length; index++) {
      if (existing[index].uid !== account.uid && next.length < 10) {
        next.push(existing[index]);
      }
    }
    await HoboStore.saveAccounts(next);
    return account;
  }

  static async selfAccount(): Promise<HoboAccount | null> {
    if (!HoboSession.hasSession()) {
      return null;
    }
    const uid: string = HoboSession.uid();
    if (uid.length === 0) {
      return null;
    }
    const accounts: HoboAccount[] = await HoboStore.getAccounts();
    let cached: HoboAccount | null = null;
    for (let index = 0; index < accounts.length; index++) {
      if (accounts[index].uid === uid) {
        cached = accounts[index];
        break;
      }
    }
    if (cached !== null && cached.name.length > 0) {
      return cached;
    }
    try {
      const user: HoboUser | null = await HoboApi.profile(uid, HoboRepo.cookie());
      if (user === null) {
        return cached;
      }
      const account: HoboAccount = new HoboAccount();
      account.uid = uid;
      account.name = user.screenName;
      account.avatar = user.avatarLarge;
      account.cookie = HoboRepo.cookie();
      const next: HoboAccount[] = [];
      next.push(account);
      for (let index = 0; index < accounts.length; index++) {
        if (accounts[index].uid !== uid && next.length < 10) {
          next.push(accounts[index]);
        }
      }
      await HoboStore.saveAccounts(next);
      return account;
    } catch (error) {
      return cached;
    }
  }

  static async enterGuest(): Promise<void> {
    if (HoboSession.getVisitor().length > 0) {
      HoboSession.setGuest(true);
      return;
    }
    try {
      const visitor: string = await HoboApi.genVisitor();
      HoboSession.setVisitor(visitor);
      await HoboStore.saveVisitorCookie(visitor);
      hilog.info(HoboRepo.DOMAIN, 'HoboRepo', 'visitor ready length=%{public}d', visitor.length);
    } catch (error) {
      hilog.error(HoboRepo.DOMAIN, 'HoboRepo', 'visitor failed');
      HoboSession.setVisitor(HoboStore.getVisitorCookie());
    }
    HoboSession.setGuest(true);
  }

  static async logout(): Promise<void> {
    await HoboStore.clearSession();
    HoboSession.clear();
    HoboSession.setVisitor(HoboStore.getVisitorCookie());
    HoboRepo.stValue = '';
    HoboRepo.stAt = 0;
    HoboRepo.photoCache.clear();
    HoboRepo.photoKeys = [];
    AppStorage.setOrCreate('hoboLoggedIn', false);
    AppStorage.setOrCreate('hoboGuest', false);
    AppStorage.setOrCreate('hoboUid', '');
    AppStorage.setOrCreate('hoboName', '');
    AppStorage.setOrCreate('hoboAvatar', '');
  }

  static cookie(): string {
    return HoboSession.cookie();
  }

  static async ensureReadableCookie(): Promise<string> {
    let cookie: string = HoboRepo.cookie();
    if (cookie.length > 0) {
      return cookie;
    }
    try {
      await HoboRepo.enterGuest();
      cookie = HoboSession.getVisitor();
    } catch (error) {
      cookie = '';
    }
    return cookie;
  }

  static async getSt(force: boolean = false): Promise<string> {
    const now: number = Date.now();
    if (!force && HoboRepo.stValue.length > 0 && now - HoboRepo.stAt < 10 * 60 * 1000) {
      return HoboRepo.stValue;
    }
    const cookie: string = HoboRepo.cookie();
    if (cookie.length === 0) {
      return '';
    }
    const config: HoboConfig = await HoboApi.getConfig(cookie);
    HoboRepo.stValue = config.st;
    HoboRepo.stAt = now;
    return HoboRepo.stValue;
  }

  static async feed(tab: string, cursor: string): Promise<HoboFeedPage> {
    const cookie: string = await HoboRepo.ensureReadableCookie();
    if (tab === 'follow') {
      return HoboApi.friends(cursor, cookie);
    }
    if (tab === 'circle') {
      return HoboApi.circle(cursor, cookie);
    }
    if (tab === 'special') {
      return HoboApi.specialFeed(cursor, HoboRepo.desktopCookie());
    }
    if (tab.startsWith('group:')) {
      return HoboApi.groupFeed(tab.substring('group:'.length), cursor, HoboRepo.desktopCookie());
    }
    if (tab === 'favorites') {
      if (!HoboSession.hasSession()) {
        const local: HoboFeedPage = new HoboFeedPage();
        local.items = HoboRepo.localFavorites();
        for (let index = 0; index < local.items.length; index++) {
          local.items[index].favorited = true;
        }
        local.hasMore = false;
        local.cursor = null;
        return local;
      }
      let page: number = 1;
      if (cursor.startsWith('page:')) {
        const parsed: number = Number.parseInt(cursor.substring(5));
        if (!Number.isNaN(parsed) && parsed > 1) {
          page = parsed;
        }
      }
      const online: HoboFeedPage = await HoboRepo.favoriteList(page);
      for (let index = 0; index < online.items.length; index++) {
        online.items[index].favorited = true;
      }
      return online;
    }
    if (tab === 'nearby') {
      const settings: HoboSettings = HoboSettings.load();
      return HoboApi.nearby(settings.nearbyLat, settings.nearbyLon, cursor, cookie);
    }
    if (tab === 'recommend') {
      if (cursor.startsWith('page:')) {
        const page: number = Number.parseInt(cursor.substring('page:'.length), 10);
        return HoboApi.container('102803', cookie, '', Number.isNaN(page) ? 1 : page);
      }
      return HoboApi.container('102803', cookie, cursor, 1);
    }
    return HoboApi.container(tab, cookie, cursor, 1);
  }

  static async friends(maxId: string): Promise<HoboFeedPage> {
    return HoboApi.friends(maxId, await HoboRepo.ensureReadableCookie());
  }

  static async recommend(cursor: string): Promise<HoboFeedPage> {
    return HoboRepo.feed('recommend', cursor);
  }

  static async detail(id: string): Promise<HoboStatus | null> {
    return HoboApi.statusDetail(id, await HoboRepo.ensureReadableCookie());
  }

  static async longText(id: string): Promise<string> {
    return HoboApi.statusLongText(id, await HoboRepo.ensureReadableCookie());
  }

  static async comments(id: string, mid: string, sort: string, maxId: string,
    maxIdType: string): Promise<HoboCommentPage> {
    const cookie: string = await HoboRepo.ensureReadableCookie();
    if (sort === 'time') {
      return HoboApi.commentsTime(mid, HoboRepo.desktopCookie(), maxId, maxIdType);
    }
    return HoboApi.commentsHot(id, mid, cookie, maxId, maxIdType);
  }

  static async replies(cid: string, maxId: string, maxIdType: string): Promise<HoboCommentPage> {
    return HoboApi.replies(cid, await HoboRepo.ensureReadableCookie(), maxId, maxIdType);
  }

  static async profile(uid: string): Promise<HoboUser | null> {
    return HoboApi.profile(uid, await HoboRepo.ensureReadableCookie());
  }

  static async userStatuses(uid: string, page: number): Promise<HoboFeedPage> {
    return HoboApi.userStatuses(uid, page, HoboRepo.desktopCookie());
  }

  static async userFeatured(uid: string, cursor: string): Promise<HoboFeedPage> {
    return HoboApi.userFeatured(uid, cursor, await HoboRepo.ensureReadableCookie());
  }

  static async userVideos(uid: string, cursor: string): Promise<HoboFeedPage> {
    return HoboApi.userVideos(uid, cursor, await HoboRepo.ensureReadableCookie());
  }

  static async userPhotos(uid: string, cursor: string): Promise<HoboPhotoPage> {
    const key: string = uid + '|' + cursor;
    const cached: HoboPhotoPage | undefined = HoboRepo.photoCache.get(key);
    if (cached !== undefined) {
      const cachedIndex: number = HoboRepo.photoKeys.indexOf(key);
      if (cachedIndex >= 0) {
        HoboRepo.photoKeys.splice(cachedIndex, 1);
        HoboRepo.photoKeys.push(key);
      }
      return cached;
    }
    const mobile: string = await HoboRepo.ensureReadableCookie();
    const page: HoboPhotoPage = await HoboApi.userPhotos(uid, cursor, HoboRepo.desktopCookie(), mobile);
    HoboRepo.photoCache.set(key, page);
    HoboRepo.photoKeys.push(key);
    while (HoboRepo.photoKeys.length > HoboRepo.PHOTO_CACHE_LIMIT) {
      const oldest: string | undefined = HoboRepo.photoKeys.shift();
      if (oldest !== undefined) {
        HoboRepo.photoCache.delete(oldest);
      }
    }
    return page;
  }

  static async relations(uid: string, kind: string, page: number): Promise<HoboUser[]> {
    return HoboApi.relations(uid, kind, page, HoboSession.uid(), await HoboRepo.ensureReadableCookie());
  }

  static async superTopicFeed(containerId: string, cursor: string, page: number): Promise<HoboFeedPage> {
    return HoboApi.superTopicFeed(containerId, cursor, page, await HoboRepo.ensureReadableCookie());
  }

  static async followGroups(): Promise<HoboGroup[]> {
    if (!HoboSession.hasSession()) {
      return [];
    }
    try {
      return await HoboApi.followGroups(HoboRepo.desktopCookie());
    } catch (error) {
      return [];
    }
  }

  static async search(keyword: string, type: number, page: number): Promise<HoboFeedPage> {
    return HoboApi.search(keyword, type, page, await HoboRepo.ensureReadableCookie());
  }

  static async searchUsers(keyword: string, page: number): Promise<HoboUser[]> {
    return HoboApi.searchUsers(keyword, page, await HoboRepo.ensureReadableCookie());
  }

  static async hot(filterType: number): Promise<HoboHotItem[]> {
    return HoboApi.hot(filterType, await HoboRepo.ensureReadableCookie());
  }

  static async messages(path: string, page: number): Promise<HoboMessage[]> {
    return HoboApi.messages(path, page, await HoboRepo.ensureReadableCookie());
  }

  private static sleep(ms: number): Promise<void> {
    return new Promise<void>((resolve: () => void) => {
      setTimeout(() => {
        resolve();
      }, ms);
    });
  }

  static async like(id: string, mid: string, liked: boolean): Promise<boolean> {
    let st: string = await HoboRepo.getSt();
    let lastError: HoboApiError = new HoboApiError(0, '点赞失败');
    for (let attempt = 0; attempt < 3; attempt++) {
      try {
        return await HoboApi.like(id, mid, liked, HoboRepo.cookie(), st);
      } catch (error) {
        const err: Error = error as Error;
        const message: string = HoboRepo.messageOf(err);
        if (HoboRepo.isAuthExpired(message)) {
          throw err;
        }
        lastError = error as HoboApiError;
        if (attempt >= 2) {
          break;
        }
        st = await HoboRepo.getSt(true);
        await HoboRepo.sleep(attempt === 0 ? 260 : 520);
      }
    }
    throw lastError;
  }

  static async likeComment(cid: string, liked: boolean): Promise<boolean> {
    let st: string = await HoboRepo.getSt();
    let lastError: HoboApiError = new HoboApiError(0, '点赞失败');
    for (let attempt = 0; attempt < 3; attempt++) {
      try {
        return await HoboApi.likeComment(cid, liked, HoboRepo.cookie(), st);
      } catch (error) {
        const err: Error = error as Error;
        const message: string = HoboRepo.messageOf(err);
        if (HoboRepo.isAuthExpired(message)) {
          throw err;
        }
        lastError = error as HoboApiError;
        if (attempt >= 2) {
          break;
        }
        st = await HoboRepo.getSt(true);
        await HoboRepo.sleep(attempt === 0 ? 260 : 520);
      }
    }
    throw lastError;
  }

  static async createComment(id: string, mid: string, content: string,
    picId: string = ''): Promise<boolean> {
    const st: string = await HoboRepo.getSt();
    return HoboApi.createComment(id, mid, content, HoboRepo.cookie(), st, picId);
  }

  static async replyComment(id: string, mid: string, cid: string, content: string): Promise<boolean> {
    const st: string = await HoboRepo.getSt();
    return HoboApi.replyComment(id, mid, cid, content, HoboRepo.cookie(), st);
  }

  static async repost(id: string, mid: string, content: string): Promise<boolean> {
    let st: string = await HoboRepo.getSt();
    try {
      return await HoboApi.repost(id, mid, content, HoboRepo.cookie(), st);
    } catch (error) {
      if (!(error instanceof HoboApiError) ||
        (!HoboRepo.isAuthExpired(error.message) && !HoboRepo.isTokenStale(error.message))) {
        throw error instanceof Error ? error : new HoboApiError(0, '网络异常');
      }
      st = await HoboRepo.getSt(true);
      return HoboApi.repost(id, mid, content, HoboRepo.cookie(), st);
    }
  }

  static async deleteStatus(mid: string): Promise<boolean> {
    const st: string = await HoboRepo.getSt();
    return HoboApi.deleteStatus(mid, HoboRepo.cookie(), st);
  }

  static async follow(uid: string, follow: boolean): Promise<boolean> {
    const st: string = await HoboRepo.getSt();
    return HoboApi.follow(uid, follow, HoboRepo.cookie(), st);
  }

  static async uploadImage(filePath: string, fileName: string, mime: string): Promise<string> {
    const st: string = await HoboRepo.getSt();
    return HoboApi.uploadImage(filePath, fileName, mime, HoboRepo.cookie(), st);
  }

  static async publish(content: string, picIds: string[], visible: string): Promise<boolean> {
    const st: string = await HoboRepo.getSt();
    return HoboApi.publish(content, picIds, visible, HoboRepo.cookie(), st);
  }

  static async favoriteList(page: number): Promise<HoboFeedPage> {
    let uid: string = HoboSession.uid();
    if (uid.length === 0) {
      try {
        const config: HoboConfig = await HoboApi.getConfig(HoboRepo.cookie());
        uid = config.uid;
        if (uid.length > 0) {
          const current: HoboSessionData | null = HoboSession.getCurrent();
          if (current !== null) {
            current.uid = uid;
            await HoboStore.saveSession(current);
          }
        }
      } catch (error) {
        uid = '';
      }
    }
    if (uid.length === 0) {
      throw new HoboApiError(0, '登录状态缺少 UID，请重新登录');
    }
    const targetPage: number = page < 1 ? 1 : page;
    if (targetPage <= 1) {
      HoboRepo.favoritePageIds = new Set<string>();
    }
    const result: HoboFeedPage = await HoboApi.favoriteList(uid, targetPage,
      HoboRepo.desktopCookie(), HoboRepo.favoritePageIds);
    if (result.items.length > 0) {
      const nextKnown: Set<string> = new Set<string>();
      for (let index = 0; index < result.items.length; index++) {
        nextKnown.add(result.items[index].id);
        HoboFavoriteStore.set(result.items[index], true);
      }
      HoboRepo.favoritePageIds = nextKnown;
    }
    return result;
  }

  static isLocalFavorite(id: string): boolean {
    return HoboFavoriteStore.contains(id);
  }

  static localFavorites(): HoboStatus[] {
    return HoboFavoriteStore.list();
  }

  static async toggleFavorite(status: HoboStatus): Promise<HoboFavoriteResult> {
    const result: HoboFavoriteResult = new HoboFavoriteResult();
    const target: boolean = !status.favorited;
    if (HoboSession.hasSession()) {
      try {
        await HoboRepo.setFavorite(status.id, target);
        result.favorited = target;
        HoboFavoriteStore.set(status, target);
      } catch (error) {
        result.favorited = status.favorited;
        result.syncError = HoboRepo.messageOf(error as Error);
      }
      return result;
    }
    result.favorited = HoboFavoriteStore.toggle(status);
    result.syncError = '未登录';
    return result;
  }

  static async setFavorite(id: string, favorited: boolean): Promise<boolean> {
    let xsrf: string = await HoboRepo.desktopXsrf();
    try {
      return await HoboApi.setFavorite(id, favorited, HoboRepo.desktopCookie(), xsrf);
    } catch (error) {
      if (error instanceof HoboApiError && HoboRepo.isAuthExpired(error.message)) {
        throw error;
      }
      xsrf = await HoboRepo.desktopXsrf();
      if (xsrf.length === 0) {
        throw error instanceof Error ? error : new HoboApiError(0, '收藏失败');
      }
      return HoboApi.setFavorite(id, favorited, HoboRepo.desktopCookie(), xsrf);
    }
  }

  static async editHistory(mid: string, page: number): Promise<HoboFeedPage> {
    return HoboApi.editHistory(mid, page, HoboRepo.desktopCookie());
  }

  static async superTopics(containerId: string, page: number): Promise<HoboSuperTopic[]> {
    return HoboApi.superTopics(containerId, page, await HoboRepo.ensureReadableCookie());
  }

  static async checkInSuperTopic(id: string): Promise<boolean> {
    const xsrf: string = await HoboRepo.desktopXsrf();
    return HoboApi.checkInSuperTopic(id, HoboRepo.desktopCookie(), xsrf);
  }

  static async chatList(uid: string, gid: string, maxId: string): Promise<HoboChatMessage[]> {
    return HoboApi.chatList(uid, gid, maxId, await HoboRepo.ensureReadableCookie());
  }

  static async sendChat(uid: string, gid: string, content: string): Promise<boolean> {
    const st: string = await HoboRepo.getSt();
    return HoboApi.sendChat(uid, gid, content, HoboRepo.cookie(), st);
  }

  static mobileXsrf(): string {
    const session: HoboSessionData | null = HoboSession.getCurrent();
    if (session === null) {
      return '';
    }
    let token: string = HoboCookieJar.cookieValue(session.cookies, 'm.weibo.cn', 'XSRF-TOKEN');
    if (token.length === 0) {
      token = HoboCookieJar.cookieValue(session.cookies, 'weibo.com', 'XSRF-TOKEN');
    }
    return token;
  }

  private static anyXsrf(cookies: Record<string, string>): string {
    const domains: string[] = Object.keys(cookies);
    for (let index = 0; index < domains.length; index++) {
      const token: string = HoboCookieJar.cookieValue(cookies, domains[index], 'XSRF-TOKEN');
      if (token.length > 0) {
        return token;
      }
    }
    return '';
  }

  static async desktopXsrf(): Promise<string> {
    const session: HoboSessionData | null = HoboSession.getCurrent();
    if (session === null) {
      return '';
    }
    let token: string = HoboCookieJar.cookieValue(session.cookies, 'weibo.com', 'XSRF-TOKEN');
    if (token.length === 0) {
      token = HoboRepo.anyXsrf(session.cookies);
    }
    if (token.length > 0) {
      return token;
    }
    try {
      await HoboHttpClient.get('weibo.com', '/', HoboRepo.desktopCookie(),
        HoboApi.desktopHeaders('https://weibo.com/'));
    } catch (error) {
      return HoboRepo.anyXsrf(session.cookies);
    }
    const current: HoboSessionData | null = HoboSession.getCurrent();
    if (current === null) {
      return '';
    }
    token = HoboCookieJar.cookieValue(current.cookies, 'weibo.com', 'XSRF-TOKEN');
    if (token.length === 0) {
      token = HoboRepo.anyXsrf(current.cookies);
    }
    return token;
  }

  private static installCookieSink(): void {
    if (HoboRepo.sinkInstalled) {
      return;
    }
    HoboRepo.sinkInstalled = true;
    HoboHttpClient.cookieSink = (host: string, setCookies: string[]): void => {
      const session: HoboSessionData | null = HoboSession.getCurrent();
      if (session === null) {
        return;
      }
      const table: Record<string, string> = HoboCookieJar.absorb(session.cookies, host, setCookies);
      session.cookies = table;
      const header: string = HoboCookieJar.authHeaderFor(table, 'm.weibo.cn');
      if (header.length > 0) {
        session.cookie = header;
      }
      HoboStore.saveSession(session);
    };
  }

  static desktopCookie(): string {
    const session: HoboSessionData | null = HoboSession.getCurrent();
    if (session === null) {
      return HoboRepo.cookie();
    }
    const header: string = HoboCookieJar.desktopAuthHeaderFor(session.cookies, 'weibo.com');
    return header.length > 0 ? header : session.cookie;
  }

  static messageOf(error: Error): string {
    if (error instanceof HoboApiError) {
      return error.message;
    }
    return error.message ?? '网络异常';
  }
}
