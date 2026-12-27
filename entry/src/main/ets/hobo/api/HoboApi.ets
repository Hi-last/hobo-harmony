import { HoboApiError, HoboHttpClient } from './HoboHttpClient';
import { hilog } from '@kit.PerformanceAnalysisKit';
import {
  HoboChatMessage,
  HoboCommentPage,
  HoboConfig,
  HoboConfigEnvelope,
  HoboFeedPage,
  HoboGroup,
  HoboHotItem,
  HoboMessage,
  HoboPhotoPage,
  HoboStatus,
  HoboSuperTopic,
  HoboUser,
  HoboVisitorEnvelope
} from '../data/HoboModels';
import { HoboJson } from '../data/HoboJson';
import { HoboStatusParser } from '../data/HoboStatusParser';
import { HoboConstants } from '../utils/HoboConstants';

class HoboIdBody {
  id: string = '';

  constructor(id: string) {
    this.id = id;
  }
}

class HoboPhotoFallback {
  index: number = 0;
  mid: string = '';

  constructor(index: number, mid: string) {
    this.index = index;
    this.mid = mid;
  }
}

class HoboPhotoFallbackResult {
  index: number = 0;
  urls: string[] = [];

  constructor(index: number, urls: string[]) {
    this.index = index;
    this.urls = urls;
  }
}

export class HoboApi {
  private static specialGid: string = '';
  private static specialGidAt: number = 0;
  static async getConfig(cookie: string): Promise<HoboConfig> {
    const text: string = await HoboHttpClient.get(
      'm.weibo.cn', '/api/config', cookie, HoboApi.mobileHeaders());
    const envelope: HoboConfigEnvelope = JSON.parse(text) as HoboConfigEnvelope;
    const data: HoboConfig | undefined = envelope.data;
    if (data === undefined || data === null) {
      return new HoboConfig();
    }
    return data;
  }

  static async genVisitor(): Promise<string> {
    const form: Record<string, string> = {
      'cb': 'visitor_gray_callback',
      'tid': '',
      'from': 'weibo'
    };
    const headers: Record<string, string> = {
      'Referer': 'https://m.weibo.cn/'
    };
    const text: string = await HoboHttpClient.postForm(
      'visitor.passport.weibo.cn', '/visitor/genvisitor2', form, '', headers);
    const open: number = text.indexOf('(');
    const close: number = text.lastIndexOf(')');
    const jsonText: string = open >= 0 && close > open ? text.substring(open + 1, close) : text;
    const envelope: HoboVisitorEnvelope = JSON.parse(jsonText) as HoboVisitorEnvelope;
    const sub: string = envelope.data.sub ?? '';
    const subp: string = envelope.data.subp ?? '';
    if (sub.length === 0) {
      throw new Error('领取访客身份失败');
    }
    if (subp.length === 0) {
      return 'SUB=' + sub;
    }
    return 'SUB=' + sub + '; SUBP=' + subp;
  }

  static async friends(maxId: string, cookie: string): Promise<HoboFeedPage> {
    let path: string = '/feed/friends';
    if (maxId.length > 0) {
      path += '?max_id=' + encodeURIComponent(maxId);
    }
    const text: string = await HoboHttpClient.get('m.weibo.cn', path, cookie, HoboApi.mobileHeaders());
    return HoboStatusParser.parseStatusFeed(HoboApi.parseObject(text));
  }

  static async circle(maxId: string, cookie: string): Promise<HoboFeedPage> {
    let path: string = '/feed/circle';
    if (maxId.length > 0) {
      path += '?max_id=' + encodeURIComponent(maxId);
    }
    const text: string = await HoboHttpClient.get('m.weibo.cn', path, cookie, HoboApi.mobileHeaders());
    return HoboStatusParser.parseStatusFeed(HoboApi.parseObject(text));
  }

  static async container(containerId: string, cookie: string, sinceId: string,
    page: number): Promise<HoboFeedPage> {
    let path: string = '/api/container/getIndex?containerid=' + encodeURIComponent(containerId);
    if (page > 1) {
      path += '&page=' + page.toString();
    } else if (sinceId.length > 0) {
      path += '&since_id=' + encodeURIComponent(sinceId);
    }
    const text: string = await HoboHttpClient.get('m.weibo.cn', path, cookie, HoboApi.mobileHeaders());
    return HoboStatusParser.parseCards(HoboApi.parseObject(text), page);
  }

  static async specialFeed(cursor: string, cookie: string): Promise<HoboFeedPage> {
    const gid: string = await HoboApi.loadSpecialGid(cookie);
    if (gid.length === 0) {
      const page: HoboFeedPage = new HoboFeedPage();
      page.hasMore = false;
      return page;
    }
    return HoboApi.groupFeed(gid, cursor, cookie);
  }

  static async groupFeed(gid: string, cursor: string, cookie: string): Promise<HoboFeedPage> {
    const page: HoboFeedPage = new HoboFeedPage();
    if (gid.length === 0) {
      page.hasMore = false;
      return page;
    }
    let path: string = '/ajax/feed/groupstimeline?list_id=' + encodeURIComponent(gid) +
      '&refresh=4&fast_refresh=1&count=25';
    if (cursor.length > 0) {
      path += '&max_id=' + encodeURIComponent(cursor);
    }
    const headers: Record<string, string> = HoboApi.desktopHeaders('https://weibo.com/');
    const text: string = await HoboHttpClient.get('weibo.com', path, cookie, headers);
    const root: Record<string, Object> = HoboApi.parseObject(text);
    const data: Record<string, Object> | null = HoboJson.obj(root, 'data');
    let list: Object[] = HoboJson.arr(root, 'statuses');
    if (list.length === 0 && data !== null) {
      list = HoboJson.arr(data, 'statuses');
    }
    for (let index = 0; index < list.length; index++) {
      const raw: Record<string, Object> | null = HoboJson.objFrom(list[index]);
      if (raw !== null) {
        page.items.push(HoboStatusParser.parseStatus(raw));
      }
    }
    const next: string = HoboJson.firstNonEmpty([
      HoboJson.str(root, 'max_id_str'),
      HoboJson.str(root, 'max_id'),
      data !== null ? HoboJson.str(data, 'max_id_str') : '',
      data !== null ? HoboJson.str(data, 'since_id') : ''
    ]);
    page.cursor = next.length > 0 && next !== '0' ? next : null;
    page.hasMore = page.cursor !== null;
    return page;
  }

  static async followGroups(cookie: string): Promise<HoboGroup[]> {
    const result: HoboGroup[] = [];
    const headers: Record<string, string> = HoboApi.desktopHeaders('https://weibo.com/');
    const text: string = await HoboHttpClient.get(
      'weibo.com', '/ajax/feed/allGroups?is_new_segment=1&fetch_hot=1', cookie, headers);
    const root: Record<string, Object> = HoboApi.parseObject(text);
    const groups: Object[] = HoboJson.arr(root, 'groups');
    for (let groupIndex = 0; groupIndex < groups.length; groupIndex++) {
      const category: Record<string, Object> | null = HoboJson.objFrom(groups[groupIndex]);
      if (category === null) {
        continue;
      }
      const items: Object[] = HoboJson.arr(category, 'group');
      for (let index = 0; index < items.length; index++) {
        const item: Record<string, Object> | null = HoboJson.objFrom(items[index]);
        if (item === null) {
          continue;
        }
        const title: string = HoboJson.str(item, 'title');
        const gid: string = HoboJson.firstNonEmpty([
          HoboJson.str(item, 'gid'),
          HoboJson.str(item, 'id')
        ]);
        if (title.length > 0 && gid.length > 0 && title !== '特别关注') {
          result.push(new HoboGroup(title, gid));
        }
      }
    }
    return result;
  }

  static async nearby(lat: string, lon: string, cursor: string, cookie: string): Promise<HoboFeedPage> {
    const pageNumber: number = cursor.startsWith('page:')
      ? Number.parseInt(cursor.substring('page:'.length), 10) : 1;
    const page: number = Number.isNaN(pageNumber) ? 1 : pageNumber;
    const path: string = '/api/feed/trendtop?containerid=102803_2222&lat=' + encodeURIComponent(lat) +
      '&lon=' + encodeURIComponent(lon) + '&page=' + page.toString();
    const text: string = await HoboHttpClient.get('m.weibo.cn', path, cookie, HoboApi.mobileHeaders());
    const root: Record<string, Object> = HoboApi.parseObject(text);
    let result: HoboFeedPage = HoboStatusParser.parseCards(root, page);
    if (result.items.length === 0) {
      result = HoboStatusParser.parseStatusFeed(root);
    }
    if (result.cursor === null && result.items.length > 0) {
      result.cursor = 'page:' + (page + 1).toString();
      result.hasMore = true;
    }
    return result;
  }

  private static async loadSpecialGid(cookie: string): Promise<string> {
    if (HoboApi.specialGid.length > 0 &&
      Date.now() - HoboApi.specialGidAt < 10 * 60 * 1000) {
      return HoboApi.specialGid;
    }
    const headers: Record<string, string> = HoboApi.desktopHeaders('https://weibo.com/');
    const text: string = await HoboHttpClient.get(
      'weibo.com', '/ajax/feed/allGroups?is_new_segment=1&fetch_hot=1', cookie, headers);
    const root: Record<string, Object> = HoboApi.parseObject(text);
    const groups: Object[] = HoboJson.arr(root, 'groups');
    for (let groupIndex = 0; groupIndex < groups.length; groupIndex++) {
      const category: Record<string, Object> | null = HoboJson.objFrom(groups[groupIndex]);
      if (category === null) {
        continue;
      }
      const items: Object[] = HoboJson.arr(category, 'group');
      for (let index = 0; index < items.length; index++) {
        const item: Record<string, Object> | null = HoboJson.objFrom(items[index]);
        if (item === null) {
          continue;
        }
        if (HoboJson.str(item, 'title') === '特别关注') {
          const gid: string = HoboJson.firstNonEmpty([
            HoboJson.str(item, 'gid'),
            HoboJson.str(item, 'id')
          ]);
          if (gid.length > 0) {
            HoboApi.specialGid = gid;
            HoboApi.specialGidAt = Date.now();
            return gid;
          }
        }
      }
    }
    return '';
  }

  static async statusDetail(id: string, cookie: string): Promise<HoboStatus | null> {
    const path: string = '/statuses/show?id=' + encodeURIComponent(id);
    const text: string = await HoboHttpClient.get('m.weibo.cn', path, cookie, HoboApi.mobileHeaders());
    const root: Record<string, Object> = HoboApi.parseObject(text);
    const data: Record<string, Object> | null = HoboJson.obj(root, 'data');
    if (data === null) {
      return null;
    }
    return HoboStatusParser.parseStatus(data);
  }

  static async statusLongText(id: string, cookie: string): Promise<string> {
    const path: string = '/statuses/extend?id=' + encodeURIComponent(id);
    const text: string = await HoboHttpClient.get('m.weibo.cn', path, cookie, HoboApi.mobileHeaders());
    const root: Record<string, Object> = HoboApi.parseObject(text);
    const data: Record<string, Object> | null = HoboJson.obj(root, 'data');
    if (data === null) {
      return '';
    }
    return HoboJson.str(data, 'longTextContent');
  }

  static async commentsHot(id: string, mid: string, cookie: string, maxId: string,
    maxIdType: string): Promise<HoboCommentPage> {
    let path: string = '/comments/hotflow?id=' + encodeURIComponent(id) +
      '&mid=' + encodeURIComponent(mid);
    if (maxId.length > 0) {
      path += '&max_id=' + encodeURIComponent(maxId);
    }
    path += '&max_id_type=' + encodeURIComponent(maxIdType.length > 0 ? maxIdType : '0');
    const text: string = await HoboHttpClient.get('m.weibo.cn', path, cookie, HoboApi.mobileHeaders());
    return HoboStatusParser.parseCommentPage(HoboApi.parseObject(text));
  }

  static async commentsTime(mid: string, cookie: string, maxId: string,
    maxIdType: string): Promise<HoboCommentPage> {
    let path: string = '/ajax/statuses/buildComments?flow=1&is_reload=1&id=' +
      encodeURIComponent(mid) + '&is_show_bulletin=2&is_mix=0&count=20&fetch_level=0';
    if (maxId.length > 0) {
      path += '&max_id=' + encodeURIComponent(maxId);
    }
    path += '&max_id_type=' + encodeURIComponent(maxIdType.length > 0 ? maxIdType : '0');
    const headers: Record<string, string> = HoboApi.desktopHeaders('https://weibo.com/');
    const text: string = await HoboHttpClient.get('weibo.com', path, cookie, headers);
    return HoboStatusParser.parseCommentPage(HoboApi.parseObject(text));
  }

  static async replies(cid: string, cookie: string, maxId: string,
    maxIdType: string): Promise<HoboCommentPage> {
    let path: string = '/comments/hotFlowChild?cid=' + encodeURIComponent(cid) +
      '&max_id=' + encodeURIComponent(maxId.length > 0 ? maxId : '0') +
      '&max_id_type=' + encodeURIComponent(maxIdType.length > 0 ? maxIdType : '0');
    const text: string = await HoboHttpClient.get('m.weibo.cn', path, cookie, HoboApi.mobileHeaders());
    return HoboStatusParser.parseReplies(HoboApi.parseObject(text));
  }

  static async profile(uid: string, cookie: string): Promise<HoboUser | null> {
    let mobile: HoboUser | null = null;
    try {
      const path: string = '/api/container/getIndex?type=uid&value=' + encodeURIComponent(uid);
      const text: string = await HoboHttpClient.get('m.weibo.cn', path, cookie, HoboApi.mobileHeaders());
      const root: Record<string, Object> = HoboApi.parseObject(text);
      const data: Record<string, Object> | null = HoboJson.obj(root, 'data');
      if (data !== null) {
        const userInfo: Record<string, Object> | null = HoboJson.obj(data, 'userInfo');
        mobile = userInfo !== null
          ? HoboStatusParser.parseUser(userInfo)
          : HoboStatusParser.parseUser(data);
      }
    } catch (error) {
      mobile = null;
    }
    const needCounts: boolean = mobile === null || mobile.statusesCount === 0 || mobile.friendsCount === 0;
    if (!needCounts) {
      return mobile;
    }
    const desktop: HoboUser | null = await HoboApi.profileDesktop(uid, cookie);
    if (mobile === null) {
      if (desktop === null) {
        return null;
      }
      if (desktop.statusesCount === 0) {
        const fallbackTotal: number = await HoboApi.profileStatusTotal(uid, cookie);
        if (fallbackTotal > 0) {
          desktop.statusesCount = fallbackTotal;
        }
      }
      return desktop;
    }
    if (desktop !== null) {
      if (desktop.statusesCount > 0) {
        mobile.statusesCount = desktop.statusesCount;
      }
      if (desktop.friendsCount > 0) {
        mobile.friendsCount = desktop.friendsCount;
      }
      if (desktop.followersCount > 0) {
        mobile.followersCount = desktop.followersCount;
      }
      if (mobile.screenName.length === 0) {
        mobile.screenName = desktop.screenName;
      }
      if (mobile.avatarLarge.length === 0) {
        mobile.avatarLarge = desktop.avatarLarge;
      }
      if (mobile.gender.length === 0) {
        mobile.gender = desktop.gender;
      }
      if (mobile.verifiedReason.length === 0) {
        mobile.verifiedReason = desktop.verifiedReason;
      }
    }
    if (mobile.statusesCount === 0) {
      const total: number = await HoboApi.profileStatusTotal(uid, cookie);
      if (total > 0) {
        mobile.statusesCount = total;
      }
    }
    return mobile;
  }

  static async profileStatusTotal(uid: string, cookie: string): Promise<number> {
    try {
      const path: string = '/api/container/getIndex?type=uid&value=' + encodeURIComponent(uid) +
        '&containerid=' + encodeURIComponent('107603' + uid);
      const text: string = await HoboHttpClient.get('m.weibo.cn', path, cookie, HoboApi.mobileHeaders());
      const root: Record<string, Object> = HoboApi.parseObject(text);
      const data: Record<string, Object> | null = HoboJson.obj(root, 'data');
      if (data !== null) {
        const total: number = HoboJson.num(data, 'total');
        if (total > 0) {
          return total;
        }
      }
    } catch (error) {
      hilog.warn(0x0103, 'HoboApi', 'profileTotal mobile failed');
    }
    try {
      const path: string = '/ajax/statuses/mymblog?uid=' + encodeURIComponent(uid) +
        '&page=1&feature=0';
      const text: string = await HoboHttpClient.get('weibo.com', path, cookie,
        HoboApi.desktopHeaders('https://weibo.com/u/' + uid));
      const root: Record<string, Object> = HoboApi.parseObject(text);
      const data: Record<string, Object> | null = HoboJson.obj(root, 'data');
      if (data === null) {
        return 0;
      }
      return HoboJson.num(data, 'total');
    } catch (error) {
      return 0;
    }
  }

  static async profileDesktop(uid: string, cookie: string): Promise<HoboUser | null> {
    try {
      const path: string = '/ajax/profile/info?uid=' + encodeURIComponent(uid);
      const text: string = await HoboHttpClient.get('weibo.com', path, cookie,
        HoboApi.desktopHeaders('https://weibo.com/u/' + uid));
      const root: Record<string, Object> = HoboApi.parseObject(text);
      const data: Record<string, Object> | null = HoboJson.obj(root, 'data');
      if (data === null) {
        return null;
      }
      const userRaw: Record<string, Object> | null = HoboJson.obj(data, 'user');
      if (userRaw !== null) {
        return HoboStatusParser.parseUser(userRaw);
      }
      return HoboStatusParser.parseUser(data);
    } catch (error) {
      return null;
    }
  }

  static async userStatuses(uid: string, page: number, cookie: string): Promise<HoboFeedPage> {
    const path: string = '/ajax/statuses/mymblog?uid=' + encodeURIComponent(uid) +
      '&page=' + page.toString() + '&feature=0';
    const headers: Record<string, string> = HoboApi.desktopHeaders('https://weibo.com/u/' + uid);
    const text: string = await HoboHttpClient.get('weibo.com', path, cookie, headers);
    return HoboApi.parseDesktopStatusPage(HoboApi.parseObject(text), page);
  }

  static async userFeatured(uid: string, cursor: string, cookie: string): Promise<HoboFeedPage> {
    const containerId: string = '231002' + uid + '_-_HOTMBLOG';
    let page: number = 1;
    let sinceId: string = '';
    if (cursor.startsWith('page:')) {
      const parsed: number = Number.parseInt(cursor.substring('page:'.length), 10);
      page = Number.isNaN(parsed) ? 1 : parsed;
    } else if (cursor.length > 0) {
      sinceId = cursor;
    }
    return HoboApi.container(containerId, cookie, sinceId, page);
  }

  static async userVideos(uid: string, cursor: string, cookie: string): Promise<HoboFeedPage> {
    const containerId: string = '231567' + uid;
    return HoboApi.container(containerId, cookie, cursor, 1);
  }

  private static async photoFallback(entry: HoboPhotoFallback,
    mobileCookie: string): Promise<HoboPhotoFallbackResult> {
    const urls: string[] = [];
    try {
      const detail: HoboStatus | null = await HoboApi.statusDetail(entry.mid, mobileCookie);
      if (detail !== null) {
        for (let picIndex = 0; picIndex < detail.pics.length; picIndex++) {
          const pic = detail.pics[picIndex];
          const url: string = pic.large.length > 0 ? pic.large : pic.url;
          if (url.length > 0) {
            urls.push(url);
          }
        }
      }
    } catch (error) {
      return new HoboPhotoFallbackResult(entry.index, []);
    }
    return new HoboPhotoFallbackResult(entry.index, urls);
  }

  static async userPhotos(uid: string, cursor: string, cookie: string, mobileCookie: string): Promise<HoboPhotoPage> {
    const page: HoboPhotoPage = new HoboPhotoPage();
    let path: string = '/ajax/profile/getImageWall?uid=' + encodeURIComponent(uid);
    if (cursor.length > 0) {
      path += '&sinceid=' + encodeURIComponent(cursor);
    }
    const headers: Record<string, string> = HoboApi.desktopHeaders('https://weibo.com/u/' + uid);
    let root: Record<string, Object> = {};
    try {
      const text: string = await HoboHttpClient.get('weibo.com', path, cookie, headers);
      root = HoboApi.parseObject(text);
    } catch (error) {
      root = {};
    }
    const data: Record<string, Object> | null = HoboJson.obj(root, 'data');
    if (data !== null) {
      const list: Object[] = HoboJson.arr(data, 'list');
      const slots: string[][] = [];
      const fallbacks: HoboPhotoFallback[] = [];
      for (let index = 0; index < list.length; index++) {
        slots.push([]);
        const raw: Record<string, Object> | null = HoboJson.objFrom(list[index]);
        if (raw === null) {
          continue;
        }
        const picInfo: Record<string, Object> | null = HoboJson.obj(raw, 'pic_info');
        let directUrl: string = HoboJson.firstNonEmpty([
          HoboJson.str(raw, 'url'),
          HoboJson.str(raw, 'pic'),
          HoboJson.str(raw, 'large'),
          HoboJson.str(raw, 'original')
        ]);
        if (directUrl.length === 0 && picInfo !== null) {
          directUrl = HoboJson.firstNonEmpty([
            HoboJson.str(picInfo, 'url'),
            HoboJson.str(picInfo, 'large'),
            HoboJson.str(picInfo, 'pic')
          ]);
        }
        if (directUrl.length > 0) {
          slots[index].push(directUrl);
          continue;
        }
        const mid: string = HoboJson.firstNonEmpty([
          HoboJson.str(raw, 'mid'),
          HoboJson.str(raw, 'idstr'),
          HoboJson.str(raw, 'id')
        ]);
        if (mid.length > 0) {
          fallbacks.push(new HoboPhotoFallback(index, mid));
        }
      }
      const batchSize: number = 5;
      for (let start = 0; start < fallbacks.length; start += batchSize) {
        const batch: HoboPhotoFallback[] = fallbacks.slice(start, start + batchSize);
        const tasks: Promise<HoboPhotoFallbackResult>[] = [];
        for (let i = 0; i < batch.length; i++) {
          tasks.push(HoboApi.photoFallback(batch[i], mobileCookie));
        }
        const results: HoboPhotoFallbackResult[] = await Promise.all(tasks);
        for (let i = 0; i < results.length; i++) {
          slots[results[i].index] = results[i].urls;
        }
      }
      for (let index = 0; index < slots.length; index++) {
        for (let urlIndex = 0; urlIndex < slots[index].length; urlIndex++) {
          page.items.push(slots[index][urlIndex]);
        }
      }
      const sinceId: string = HoboJson.firstNonEmpty([
        HoboJson.str(data, 'since_id'),
        HoboJson.str(data, 'sinceid')
      ]);
      if (sinceId.length > 0 && sinceId !== '0') {
        page.cursor = sinceId;
        page.hasMore = true;
      } else {
        page.cursor = null;
        page.hasMore = false;
      }
    }
    if (page.items.length === 0) {
      try {
        const feed: HoboFeedPage = await HoboApi.container('107803' + uid, mobileCookie, '', 1);
        const urls: string[] = [];
        for (let index = 0; index < feed.items.length; index++) {
          const pics = feed.items[index].pics;
          for (let picIndex = 0; picIndex < pics.length; picIndex++) {
            const url: string = pics[picIndex].large.length > 0 ? pics[picIndex].large : pics[picIndex].url;
            if (url.length > 0 && urls.indexOf(url) < 0) {
              urls.push(url);
            }
          }
        }
        page.items = urls;
        page.cursor = null;
        page.hasMore = false;
      } catch (error) {
        page.items = [];
      }
    }
    return page;
  }

  static async relations(uid: string, kind: string, page: number, ownUid: string,
    cookie: string): Promise<HoboUser[]> {
    let containerId: string = '';
    let sinceId: string = '';
    if (kind === 'following') {
      containerId = uid === ownUid ? '231093_-_selffollowed' : '231051_-_followers_-_' + uid;
    } else {
      if (uid === ownUid) {
        containerId = '231016_-_selffans';
        if (page > 1) {
          sinceId = ((page - 1) * 20).toString();
        }
      } else {
        containerId = '231051_-_fans_-_' + uid;
      }
    }
    let path: string = '/api/container/getIndex?containerid=' + encodeURIComponent(containerId);
    if (page > 1 && sinceId.length === 0) {
      path += '&page=' + page.toString();
    } else if (sinceId.length > 0) {
      path += '&since_id=' + encodeURIComponent(sinceId);
    }
    const text: string = await HoboHttpClient.get('m.weibo.cn', path, cookie, HoboApi.mobileHeaders());
    return HoboStatusParser.parseSearchUsers(HoboApi.parseObject(text));
  }

  static async superTopicFeed(containerId: string, cursor: string, page: number,
    cookie: string): Promise<HoboFeedPage> {
    const id: string = containerId.length > 0 ? containerId + '_-_feed' : '';
    return HoboApi.container(id, cookie, cursor, page);
  }

  static async search(keyword: string, type: number, page: number,
    cookie: string): Promise<HoboFeedPage> {
    const cid: string = '100103type=' + type.toString() + '&q=' + keyword;
    return HoboApi.container(cid, cookie, '', page);
  }

  static async searchUsers(keyword: string, page: number, cookie: string): Promise<HoboUser[]> {
    const cid: string = '100103type=3&q=' + keyword + '&t=0';
    let path: string = '/api/container/getIndex?containerid=' + encodeURIComponent(cid);
    if (page > 1) {
      path += '&page=' + page.toString();
    }
    const text: string = await HoboHttpClient.get('m.weibo.cn', path, cookie, HoboApi.mobileHeaders());
    return HoboStatusParser.parseSearchUsers(HoboApi.parseObject(text));
  }

  static async hot(filterType: number, cookie: string): Promise<HoboHotItem[]> {
    const cid: string = '106003type=25&t=3&disable_hot=1&filter_type=' + filterType.toString();
    const path: string = '/api/container/getIndex?containerid=' + encodeURIComponent(cid);
    const text: string = await HoboHttpClient.get('m.weibo.cn', path, cookie, HoboApi.mobileHeaders());
    const items: HoboHotItem[] = HoboStatusParser.parseHot(HoboApi.parseObject(text));
    if (items.length > 0) {
      return items;
    }
    try {
      const desktopText: string = await HoboHttpClient.get(
        'weibo.com', '/ajax/side/hotSearch', cookie,
        HoboApi.desktopHeaders('https://weibo.com/'));
      return HoboStatusParser.parseDesktopHot(HoboApi.parseObject(desktopText));
    } catch (error) {
      return items;
    }
  }

  static async messages(path: string, page: number, cookie: string): Promise<HoboMessage[]> {
    const target: string = path + '?page=' + page.toString();
    const text: string = await HoboHttpClient.get('m.weibo.cn', target, cookie, HoboApi.mobileHeaders());
    return HoboStatusParser.parseMessages(HoboApi.parseObject(text));
  }

  static async like(id: string, mid: string, liked: boolean, cookie: string,
    st: string): Promise<boolean> {
    const target: string = mid.length > 0 ? mid : id;
    const path: string = liked ? '/api/attitudes/destroy' : '/api/attitudes/create';
    const form: Record<string, string> = { 'id': target };
    if (!liked) {
      form['attitude'] = 'heart';
    }
    if (st.length > 0) {
      form['st'] = st;
    }
    const headers: Record<string, string> = HoboApi.mobileHeaders(st);
    const text: string = await HoboHttpClient.postForm('m.weibo.cn', path, form, cookie, headers, 12000);
    if (HoboApi.writeOk(text)) {
      return true;
    }
    hilog.warn(0x0001, 'HoboWrite', 'like failed: %{public}s', HoboApi.trim(text));
    throw new HoboApiError(0, HoboApi.writeMessage(text, '点赞失败'));
  }

  static async likeComment(cid: string, liked: boolean, cookie: string,
    st: string): Promise<boolean> {
    const path: string = liked ? '/api/comments/unlike' : '/api/comments/like';
    const form: Record<string, string> = { 'id': cid };
    if (st.length > 0) {
      form['st'] = st;
    }
    const headers: Record<string, string> = HoboApi.mobileHeaders(st);
    const text: string = await HoboHttpClient.postForm('m.weibo.cn', path, form, cookie, headers, 12000);
    if (HoboApi.writeOk(text)) {
      return true;
    }
    hilog.warn(0x0001, 'HoboWrite', 'like comment failed: %{public}s', HoboApi.trim(text));
    throw new HoboApiError(0, HoboApi.writeMessage(text, '点赞失败'));
  }

  static async createComment(id: string, mid: string, content: string, cookie: string,
    st: string, picId: string = ''): Promise<boolean> {
    const form: Record<string, string> = { 'id': id, 'mid': mid, 'content': content };
    if (picId.length > 0) {
      form['pic_id'] = picId;
    }
    if (st.length > 0) {
      form['st'] = st;
    }
    const text: string = await HoboHttpClient.postForm(
      'm.weibo.cn', '/api/comments/create', form, cookie, HoboApi.mobileHeaders(st));
    return HoboJson.str(HoboApi.parseObject(text), 'ok') === '1';
  }

  static async replyComment(id: string, mid: string, cid: string, content: string, cookie: string,
    st: string): Promise<boolean> {
    const form: Record<string, string> = { 'id': id, 'mid': mid, 'cid': cid, 'content': content };
    if (st.length > 0) {
      form['st'] = st;
    }
    const text: string = await HoboHttpClient.postForm(
      'm.weibo.cn', '/api/comments/reply', form, cookie, HoboApi.mobileHeaders(st));
    return HoboJson.str(HoboApi.parseObject(text), 'ok') === '1';
  }

  static async repost(id: string, mid: string, content: string, cookie: string,
    st: string): Promise<boolean> {
    const target: string = mid.length > 0 ? mid : id;
    const form: Record<string, string> = { 'id': target, 'mid': target, 'content': content };
    if (st.length > 0) {
      form['st'] = st;
    }
    const headers: Record<string, string> = HoboApi.mobileHeaders(st);
    const text: string = await HoboHttpClient.postForm(
      'm.weibo.cn', '/api/statuses/repost', form, cookie, headers);
    if (HoboApi.writeOk(text)) {
      return true;
    }
    hilog.warn(0x0001, 'HoboWrite', 'repost failed: %{public}s', HoboApi.trim(text));
    throw new HoboApiError(0, HoboApi.writeMessage(text, '转发失败'));
  }

  static async deleteStatus(mid: string, cookie: string, st: string): Promise<boolean> {
    const form: Record<string, string> = { 'mid': mid };
    if (st.length > 0) {
      form['st'] = st;
    }
    const text: string = await HoboHttpClient.postForm(
      'm.weibo.cn', '/profile/delMyblog', form, cookie, HoboApi.mobileHeaders(st));
    return HoboJson.str(HoboApi.parseObject(text), 'ok') === '1';
  }

  static async follow(uid: string, follow: boolean, cookie: string, st: string): Promise<boolean> {
    const path: string = follow ? '/api/friendships/create' : '/api/friendships/destory';
    const form: Record<string, string> = { 'uid': uid };
    if (st.length > 0) {
      form['st'] = st;
    }
    const text: string = await HoboHttpClient.postForm('m.weibo.cn', path, form, cookie, HoboApi.mobileHeaders(st));
    return HoboJson.str(HoboApi.parseObject(text), 'ok') === '1';
  }

  static async uploadImage(filePath: string, fileName: string, mime: string,
    cookie: string, st: string): Promise<string> {
    const fields: Record<string, string> = {};
    if (st.length > 0) {
      fields['st'] = st;
    }
    const text: string = await HoboHttpClient.postMultipart(
      'm.weibo.cn', '/api/statuses/uploadPic', fields, filePath, 'pic', fileName, mime,
      cookie, HoboApi.mobileHeaders(st));
    const root: Record<string, Object> = HoboApi.parseObject(text);
    const data: Record<string, Object> | null = HoboJson.obj(root, 'data');
    if (data !== null) {
      return HoboJson.firstNonEmpty([
        HoboJson.str(data, 'pic_id'),
        HoboJson.str(data, 'picid')
      ]);
    }
    return '';
  }

  static async publish(content: string, picIds: string[], visible: string,
    cookie: string, st: string): Promise<boolean> {
    const form: Record<string, string> = {
      'content': content,
      'visible': visible,
      'pic_ids': picIds.join(',')
    };
    if (st.length > 0) {
      form['st'] = st;
    }
    const text: string = await HoboHttpClient.postForm(
      'm.weibo.cn', '/api/statuses/update', form, cookie, HoboApi.mobileHeaders(st));
    return HoboJson.str(HoboApi.parseObject(text), 'ok') === '1';
  }

  static async favoriteList(uid: string, page: number, cookie: string,
    known?: Set<string>): Promise<HoboFeedPage> {
    const path: string = '/ajax/favorites/all_fav?uid=' + encodeURIComponent(uid) +
      '&page=' + page.toString();
    const headers: Record<string, string> = HoboApi.desktopHeaders('https://weibo.com/fav');
    const text: string = await HoboHttpClient.get('weibo.com', path, cookie, headers);
    const root: Record<string, Object> = HoboApi.parseObject(text);
    const okValue: Object | undefined = root['ok'];
    if (okValue !== undefined && okValue !== null) {
      const okText: string = typeof okValue === 'number' ? okValue.toString()
        : (typeof okValue === 'string' ? okValue : '');
      if (okText.length > 0 && okText !== '1') {
        const why: string = HoboJson.firstNonEmpty([
          HoboJson.str(root, 'msg'),
          HoboJson.str(root, 'message'),
          '收藏没拉到'
        ]);
        throw new HoboApiError(0, why);
      }
    }
    const data: Record<string, Object> | null = HoboJson.obj(root, 'data');
    const dataValue: Object | undefined = root['data'];
    let list: Object[] = [];
    let hasEntries: boolean = false;
    if (Array.isArray(dataValue)) {
      list = dataValue as Object[];
      hasEntries = true;
    }
    if (!hasEntries && data !== null) {
      const keys: string[] = ['statuses', 'list', 'favorites', 'data'];
      for (let keyIndex = 0; keyIndex < keys.length; keyIndex++) {
        const value: Object | undefined = data[keys[keyIndex]];
        if (Array.isArray(value)) {
          list = value as Object[];
          hasEntries = true;
          break;
        }
      }
    }
    if (!hasEntries) {
      const rootStatuses: Object | undefined = root['statuses'];
      if (Array.isArray(rootStatuses)) {
        list = rootStatuses as Object[];
        hasEntries = true;
      }
    }
    if (!hasEntries) {
      const why: string = HoboJson.firstNonEmpty([
        HoboJson.str(root, 'msg'),
        HoboJson.str(root, 'message'),
        '返回结构无法识别'
      ]);
      throw new HoboApiError(0, '收藏没拉到：' + why);
    }
    const knownIds: Set<string> = known !== undefined ? known : new Set<string>();
    const seen: Set<string> = new Set<string>();
    const result: HoboFeedPage = new HoboFeedPage();
    let skipped: number = 0;
    for (let index = 0; index < list.length; index++) {
      const raw: Record<string, Object> | null = HoboJson.objFrom(list[index]);
      if (raw === null) {
        skipped++;
        continue;
      }
      let statusRaw: Record<string, Object> | null = HoboJson.obj(raw, 'mblog');
      if (statusRaw === null) {
        statusRaw = HoboJson.obj(raw, 'status');
      }
      if (statusRaw === null) {
        statusRaw = raw;
      }
      const parsed: HoboStatus = HoboStatusParser.parseStatus(statusRaw);
      if (parsed.id.length === 0) {
        skipped++;
        continue;
      }
      if (seen.has(parsed.id)) {
        continue;
      }
      seen.add(parsed.id);
      parsed.favorited = true;
      result.items.push(parsed);
    }
    let repeated: boolean = list.length > 0 && result.items.length > 0;
    if (repeated) {
      for (let index = 0; index < result.items.length; index++) {
        if (!knownIds.has(result.items[index].id)) {
          repeated = false;
          break;
        }
      }
    }
    result.rawCount = list.length;
    result.skipped = skipped;
    result.repeated = repeated;
    result.hasMore = list.length > 0 && !repeated;
    result.cursor = result.hasMore ? 'page:' + (page + 1).toString() : null;
    return result;
  }

  static async setFavorite(id: string, favorited: boolean, cookie: string,
    xsrf: string): Promise<boolean> {
    const path: string = favorited
      ? '/ajax/statuses/createFavorites'
      : '/ajax/statuses/destoryFavorites';
    const headers: Record<string, string> = HoboApi.desktopHeaders('https://weibo.com/fav');
    if (xsrf.length > 0) {
      headers['X-XSRF-TOKEN'] = xsrf;
    }
    const form: Record<string, string> = { 'id': id };
    const text: string = await HoboHttpClient.postForm(
      'weibo.com', path, form, cookie, headers);
    const root: Record<string, Object> = HoboApi.parseObject(text);
    if (HoboJson.bool(root, 'result') || HoboJson.str(root, 'ok') === '1') {
      return true;
    }
    hilog.warn(0x0001, 'HoboWrite', 'favorite failed: %{public}s', HoboApi.trim(text));
    throw new HoboApiError(0, HoboApi.writeMessage(text, '收藏失败'));
  }

  static async editHistory(mid: string, page: number, cookie: string): Promise<HoboFeedPage> {
    const path: string = '/ajax/statuses/editHistory?mid=' + encodeURIComponent(mid) +
      '&page=' + page.toString();
    const headers: Record<string, string> = HoboApi.desktopHeaders('https://weibo.com/');
    const text: string = await HoboHttpClient.get('weibo.com', path, cookie, headers);
    return HoboStatusParser.parseEditHistory(HoboApi.parseObject(text));
  }

  static async superTopics(containerId: string, page: number, cookie: string): Promise<HoboSuperTopic[]> {
    let path: string = '/api/container/getIndex?containerid=' + encodeURIComponent(containerId);
    if (page > 1) {
      path += '&page=' + page.toString();
    }
    const text: string = await HoboHttpClient.get('m.weibo.cn', path, cookie, HoboApi.mobileHeaders());
    return HoboStatusParser.parseSuperTopics(HoboApi.parseObject(text));
  }

  static async checkInSuperTopic(id: string, cookie: string, xsrf: string): Promise<boolean> {
    const api: string = encodeURIComponent('http://i.huati.weibo.com/aj/super/checkin');
    const path: string = '/p/aj/general/button?ajwvr=6&api=' + api +
      '&texta=' + encodeURIComponent('签到') + '&textb=' + encodeURIComponent('已签到') +
      '&status=0&id=' + encodeURIComponent(id) +
      '&location=page_100808_super_index&timezone=GMT%2B0800&lang=zh-cn&plat=Win32';
    const headers: Record<string, string> = HoboApi.desktopHeaders(
      'https://weibo.com/p/' + id + '/super_index');
    if (xsrf.length > 0) {
      headers['X-XSRF-TOKEN'] = xsrf;
    }
    const text: string = await HoboHttpClient.get('weibo.com', path, cookie, headers);
    return text.indexOf('"status":1') >= 0 || text.indexOf('签到成功') >= 0;
  }

  static async chatList(uid: string, gid: string, maxId: string, cookie: string): Promise<HoboChatMessage[]> {
    let path: string = '';
    if (gid.length > 0) {
      path = '/api/groupchat/list?gid=' + encodeURIComponent(gid) + '&count=20';
    } else {
      path = '/api/chat/list?uid=' + encodeURIComponent(uid) + '&count=20';
    }
    if (maxId.length > 0) {
      path += '&max_id=' + encodeURIComponent(maxId);
    }
    const text: string = await HoboHttpClient.get('m.weibo.cn', path, cookie, HoboApi.mobileHeaders());
    return HoboStatusParser.parseChatMessages(HoboApi.parseObject(text));
  }

  static async sendChat(uid: string, gid: string, content: string, cookie: string,
    st: string): Promise<boolean> {
    const path: string = gid.length > 0 ? '/api/groupchat/send' : '/api/chat/send';
    const form: Record<string, string> = gid.length > 0
      ? { 'gid': gid, 'content': content }
      : { 'uid': uid, 'content': content };
    if (st.length > 0) {
      form['st'] = st;
    }
    const text: string = await HoboHttpClient.postForm('m.weibo.cn', path, form, cookie, HoboApi.mobileHeaders(st));
    return HoboJson.str(HoboApi.parseObject(text), 'ok') === '1';
  }

  static parseObject(text: string): Record<string, Object> {
    try {
      return JSON.parse(text) as Record<string, Object>;
    } catch (error) {
      return {};
    }
  }

  private static parseDesktopStatusPage(root: Record<string, Object>, page: number): HoboFeedPage {
    const result: HoboFeedPage = new HoboFeedPage();
    const data: Record<string, Object> | null = HoboJson.obj(root, 'data');
    let list: Object[] = [];
    if (data !== null) {
      list = HoboJson.arr(data, 'list');
      if (list.length === 0) {
        list = HoboJson.arr(data, 'statuses');
      }
    }
    for (let index = 0; index < list.length; index++) {
      const raw: Record<string, Object> | null = HoboJson.objFrom(list[index]);
      if (raw !== null) {
        result.items.push(HoboStatusParser.parseStatus(raw));
      }
    }
    const sinceId: string = HoboJson.firstNonEmpty([
      data !== null ? HoboJson.str(data, 'since_id') : '',
      HoboJson.str(root, 'since_id')
    ]);
    if (sinceId.length > 0) {
      result.cursor = sinceId;
      result.hasMore = true;
    } else {
      result.cursor = result.items.length > 0 ? 'page:' + (page + 1).toString() : null;
      result.hasMore = result.items.length > 0;
    }
    return result;
  }

  static writeOk(text: string): boolean {
    try {
      const root: Record<string, Object> = HoboApi.parseObject(text);
      return HoboJson.str(root, 'ok') === '1' || HoboJson.bool(root, 'result');
    } catch (error) {
      return false;
    }
  }

  static readonly AUTH_EXPIRED: string = '登录状态已失效，请重新登录';

  static writeMessage(text: string, fallback: string): string {
    try {
      const root: Record<string, Object> = HoboApi.parseObject(text);
      const okValue: string = HoboJson.str(root, 'ok');
      const redirect: string = HoboJson.str(root, 'url');
      if (okValue === '-100' || redirect.indexOf('passport') >= 0 ||
        redirect.indexOf('signin') >= 0) {
        return HoboApi.AUTH_EXPIRED;
      }
      const message: string = HoboJson.firstNonEmpty([
        HoboJson.str(root, 'msg'),
        HoboJson.str(root, 'message'),
        HoboJson.str(root, 'errno'),
        HoboJson.str(root, 'error')
      ]);
      return message.length > 0 ? message : fallback;
    } catch (error) {
      return fallback;
    }
  }

  static trim(text: string): string {
    return text.length > 200 ? text.substring(0, 200) : text;
  }

  static mobileHeaders(st: string = ''): Record<string, string> {
    const headers: Record<string, string> = {
      'Referer': 'https://m.weibo.cn/',
      'X-Requested-With': 'XMLHttpRequest',
      'MWeibo-Pwa': '1'
    };
    if (st.length > 0) {
      headers['X-XSRF-TOKEN'] = st;
    }
    return headers;
  }

  static desktopHeaders(referer: string): Record<string, string> {
    const headers: Record<string, string> = {
      'User-Agent': HoboConstants.DESKTOP_UA,
      'Accept': 'application/json, text/plain, */*',
      'Referer': referer,
      'Origin': 'https://weibo.com',
      'X-Requested-With': 'XMLHttpRequest'
    };
    return headers;
  }
}
