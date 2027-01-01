import {
  HoboChatMessage,
  HoboComment,
  HoboCommentPage,
  HoboFeedPage,
  HoboHotItem,
  HoboMediaInfo,
  HoboMessage,
  HoboPhotoPage,
  HoboPic,
  HoboStatus,
  HoboSuperTopic,
  HoboUser
} from './HoboModels';
import { HoboJson } from './HoboJson';

export class HoboStatusParser {
  static parseUser(raw: Record<string, Object>): HoboUser {
    const user: HoboUser = new HoboUser();
    user.id = HoboJson.firstNonEmpty([HoboJson.str(raw, 'idstr'), HoboJson.str(raw, 'id')]);
    user.idstr = user.id;
    user.screenName = HoboJson.firstNonEmpty([HoboJson.str(raw, 'screen_name'), HoboJson.str(raw, 'name')]);
    user.name = user.screenName;
    user.avatar = HoboJson.firstNonEmpty([HoboJson.str(raw, 'profile_image_url'), HoboJson.str(raw, 'avatar')]);
    user.avatarLarge = HoboJson.firstNonEmpty([HoboJson.str(raw, 'avatar_large'), user.avatar]);
    user.description = HoboJson.str(raw, 'description');
    user.followersCount = HoboJson.num(raw, 'followers_count');
    user.friendsCount = HoboJson.num(raw, 'friends_count');
    user.statusesCount = HoboJson.num(raw, 'statuses_count');
    user.verified = HoboJson.bool(raw, 'verified');
    user.verifiedReason = HoboJson.str(raw, 'verified_reason');
    user.following = HoboJson.bool(raw, 'following');
    user.gender = HoboJson.str(raw, 'gender');
    user.coverImage = HoboJson.firstNonEmpty([
      HoboJson.str(raw, 'cover_image_phone'),
      HoboJson.str(raw, 'cover_image')
    ]);
    return user;
  }

  static parsePic(raw: Record<string, Object>): HoboPic {
    const pic: HoboPic = new HoboPic();
    pic.pid = HoboJson.str(raw, 'pid');
    const largest: Record<string, Object> | null = HoboJson.obj(raw, 'largest');
    const large: Record<string, Object> | null = HoboJson.obj(raw, 'large');
    const thumbnail: Record<string, Object> | null = HoboJson.obj(raw, 'thumbnail');
    if (largest !== null) {
      pic.large = HoboJson.str(largest, 'url');
      pic.width = HoboJson.num(largest, 'width');
      pic.height = HoboJson.num(largest, 'height');
    }
    if (large !== null) {
      const largeUrl: string = HoboJson.str(large, 'url');
      if (pic.large.length === 0) {
        pic.large = largeUrl;
      }
      if (pic.width === 0) {
        pic.width = HoboJson.num(large, 'width');
      }
      if (pic.height === 0) {
        pic.height = HoboJson.num(large, 'height');
      }
    }
    if (pic.large.length === 0) {
      pic.large = HoboJson.firstNonEmpty([
        HoboJson.str(raw, 'url'),
        HoboJson.str(raw, 'pic')
      ]);
    }
    if (thumbnail !== null) {
      pic.url = HoboJson.str(thumbnail, 'url');
    }
    if (pic.url.length === 0) {
      pic.url = pic.large;
    }
    if (pic.large.length === 0) {
      pic.large = pic.url;
    }
    pic.url = HoboStatusParser.normalizeImageUrl(pic.url);
    pic.large = HoboStatusParser.normalizeImageUrl(pic.large);
    if (pic.large.length === 0) {
      pic.large = pic.url;
    }
    if (pic.url.length === 0) {
      pic.url = pic.large;
    }
    return pic;
  }

  private static normalizeImageUrl(url: string): string {
    let value: string = url.trim();
    if (value.startsWith('//')) {
      value = 'https:' + value;
    }
    if (value.startsWith('http://')) {
      value = 'https://' + value.substring(7);
    }
    return value;
  }

  private static isRemoteUrl(url: string): boolean {
    return url.startsWith('http://') || url.startsWith('https://');
  }

  private static isImageUrl(url: string): boolean {
    const lower: string = url.toLowerCase();
    if (lower.indexOf('sinaimg.cn') >= 0) {
      return true;
    }
    return lower.indexOf('.jpg') >= 0 || lower.indexOf('.jpeg') >= 0 ||
      lower.indexOf('.png') >= 0 || lower.indexOf('.gif') >= 0 || lower.indexOf('.webp') >= 0;
  }

  private static addCommentPic(comment: HoboComment, pic: HoboPic): void {
    const candidate: string = HoboStatusParser.normalizeImageUrl(
      HoboJson.firstNonEmpty([pic.large, pic.url]));
    if (!HoboStatusParser.isRemoteUrl(candidate)) {
      return;
    }
    for (let index = 0; index < comment.pics.length; index++) {
      const existing: HoboPic = comment.pics[index];
      const existingUrl: string = HoboJson.firstNonEmpty([existing.large, existing.url]);
      if (existingUrl === candidate) {
        return;
      }
    }
    pic.large = candidate;
    if (!HoboStatusParser.isRemoteUrl(pic.url)) {
      pic.url = candidate;
    }
    comment.pics.push(pic);
  }

  private static picInfoUrl(info: Record<string, Object>): string {
    const parsed: HoboPic = HoboStatusParser.parsePic(info);
    return HoboStatusParser.normalizeImageUrl(HoboJson.firstNonEmpty([
      parsed.large,
      parsed.url,
      HoboJson.str(info, 'url'),
      HoboJson.str(info, 'large'),
      HoboJson.str(info, 'thumbnail'),
      HoboJson.str(info, 'pic_big'),
      HoboJson.str(info, 'mw2000')
    ]));
  }

  private static tagAttr(tag: string, name: string): string {
    const doubleQuote: string = name + '="';
    let start: number = tag.indexOf(doubleQuote);
    if (start >= 0) {
      start += doubleQuote.length;
      const end: number = tag.indexOf('"', start);
      if (end > start) {
        return tag.substring(start, end);
      }
    }
    const singleQuote: string = name + '=\'';
    start = tag.indexOf(singleQuote);
    if (start >= 0) {
      start += singleQuote.length;
      const end: number = tag.indexOf('\'', start);
      if (end > start) {
        return tag.substring(start, end);
      }
    }
    return '';
  }

  private static extractCommentPicFromText(comment: HoboComment): void {
    const html: string = comment.text;
    let cursor: number = 0;
    while (cursor < html.length && comment.pics.length === 0) {
      const linkStart: number = html.indexOf('<a', cursor);
      if (linkStart < 0) {
        break;
      }
      const openEnd: number = html.indexOf('>', linkStart);
      if (openEnd < 0) {
        break;
      }
      const openTag: string = html.substring(linkStart, openEnd + 1);
      const href: string = HoboStatusParser.normalizeImageUrl(
        HoboStatusParser.tagAttr(openTag, 'href'));
      if (HoboStatusParser.isRemoteUrl(href) && HoboStatusParser.isImageUrl(href)) {
        const parsed: HoboPic = new HoboPic();
        parsed.url = href;
        parsed.large = href;
        HoboStatusParser.addCommentPic(comment, parsed);
        break;
      }
      cursor = openEnd + 1;
    }
  }

  static parseMedia(raw: Record<string, Object>): HoboMediaInfo {
    const media: HoboMediaInfo = new HoboMediaInfo();
    const pageInfo: Record<string, Object> | null = HoboJson.obj(raw, 'page_info');
    if (pageInfo === null) {
      return media;
    }
    const mediaInfo: Record<string, Object> | null = HoboJson.obj(pageInfo, 'media_info');
    if (mediaInfo !== null) {
      media.streamUrl = HoboJson.firstNonEmpty([
        HoboJson.str(mediaInfo, 'stream_url'),
        HoboJson.str(mediaInfo, 'stream_url_hd')
      ]);
      media.streamUrlHd = HoboJson.firstNonEmpty([
        HoboJson.str(mediaInfo, 'stream_url_hd'),
        HoboJson.str(mediaInfo, 'stream_url')
      ]);
      media.mp4_720p = HoboJson.str(mediaInfo, 'mp4_720p_mp4');
      media.duration = HoboJson.num(mediaInfo, 'duration');
    }
    const pagePic: Record<string, Object> | null = HoboJson.obj(pageInfo, 'page_pic');
    if (pagePic !== null) {
      media.coverUrl = HoboJson.str(pagePic, 'url');
    }
    return media;
  }

  static parseStatus(raw: Record<string, Object>): HoboStatus {
    const status: HoboStatus = new HoboStatus();
    status.id = HoboJson.firstNonEmpty([HoboJson.str(raw, 'idstr'), HoboJson.str(raw, 'id')]);
    status.mid = HoboJson.firstNonEmpty([HoboJson.str(raw, 'mid'), status.id]);
    status.text = HoboJson.firstNonEmpty([
      HoboJson.str(raw, 'text'),
      HoboJson.str(raw, 'text_raw')
    ]);
    status.textPlain = HoboJson.stripHtml(status.text);
    status.createdAt = HoboJson.str(raw, 'created_at');
    status.source = HoboJson.stripHtml(HoboJson.str(raw, 'source'));
    status.region = HoboJson.firstNonEmpty([
      HoboJson.str(raw, 'region_name'),
      HoboJson.str(raw, 'region')
    ]);
    status.visible = HoboJson.str(raw, 'visible');
    status.commentsCount = HoboJson.num(raw, 'comments_count');
    status.repostsCount = HoboJson.num(raw, 'reposts_count');
    status.attitudesCount = HoboJson.num(raw, 'attitudes_count');
    status.isLongText = HoboJson.bool(raw, 'isLongText') || HoboJson.bool(raw, 'is_long_text');
    const userRaw: Record<string, Object> | null = HoboJson.obj(raw, 'user');
    if (userRaw !== null) {
      status.user = HoboStatusParser.parseUser(userRaw);
    }
    const picsRaw: Object[] = HoboJson.arr(raw, 'pics');
    const pics: HoboPic[] = [];
    for (let index = 0; index < picsRaw.length; index++) {
      const picRaw: Record<string, Object> | null = HoboJson.objFrom(picsRaw[index]);
      if (picRaw !== null) {
        pics.push(HoboStatusParser.parsePic(picRaw));
      }
    }
    if (pics.length === 0) {
      const picIds: Object[] = HoboJson.arr(raw, 'pic_ids');
      const picInfos: Record<string, Object> | null = HoboJson.obj(raw, 'pic_infos');
      if (picInfos !== null) {
        for (let index = 0; index < picIds.length; index++) {
          const idValue: Object = picIds[index];
          let pid: string = '';
          if (typeof idValue === 'string') {
            pid = idValue;
          } else if (typeof idValue === 'number') {
            pid = idValue.toString();
          }
          if (pid.length === 0) {
            continue;
          }
          const info: Record<string, Object> | null = HoboJson.obj(picInfos, pid);
          if (info !== null) {
            const parsed: HoboPic = HoboStatusParser.parsePic(info);
            if (parsed.large.length > 0 || parsed.url.length > 0) {
              if (parsed.url.length === 0) {
                parsed.url = parsed.large;
              }
              if (parsed.large.length === 0) {
                parsed.large = parsed.url;
              }
              pics.push(parsed);
            }
          }
        }
      }
      if (pics.length === 0 && picInfos !== null) {
        const keys: string[] = Object.keys(picInfos);
        for (let index = 0; index < keys.length; index++) {
          const info: Record<string, Object> | null = HoboJson.obj(picInfos, keys[index]);
          if (info !== null) {
            const parsed: HoboPic = HoboStatusParser.parsePic(info);
            if (parsed.large.length > 0 || parsed.url.length > 0) {
              if (parsed.url.length === 0) {
                parsed.url = parsed.large;
              }
              if (parsed.large.length === 0) {
                parsed.large = parsed.url;
              }
              pics.push(parsed);
            }
          }
        }
      }
    }
    status.pics = pics;
    status.media = HoboStatusParser.parseMedia(raw);
    const attitudes: Record<string, Object> | null = HoboJson.obj(raw, 'attitudes_status');
    if (attitudes !== null) {
      status.liked = HoboJson.bool(attitudes, 'like') || HoboJson.bool(attitudes, 'liked');
    }
    if (!status.liked) {
      status.liked = HoboJson.bool(raw, 'liked');
    }
    status.favorited = HoboJson.bool(raw, 'favorited');
    const retweetedRaw: Record<string, Object> | null = HoboJson.obj(raw, 'retweeted_status');
    if (retweetedRaw !== null) {
      status.retweeted = HoboStatusParser.parseStatus(retweetedRaw);
    }
    return status;
  }

  static parseCards(root: Record<string, Object>, currentPage: number): HoboFeedPage {
    const page: HoboFeedPage = new HoboFeedPage();
    const data: Record<string, Object> | null = HoboJson.obj(root, 'data');
    if (data === null) {
      return page;
    }
    const cards: Object[] = HoboJson.arr(data, 'cards');
    const seen: Set<string> = new Set<string>();
    for (let cardIndex = 0; cardIndex < cards.length; cardIndex++) {
      const card: Record<string, Object> | null = HoboJson.objFrom(cards[cardIndex]);
      if (card === null) {
        continue;
      }
      HoboStatusParser.collectFromCard(card, page.items, seen);
      const group: Object[] = HoboJson.arr(card, 'card_group');
      for (let groupIndex = 0; groupIndex < group.length; groupIndex++) {
        const child: Record<string, Object> | null = HoboJson.objFrom(group[groupIndex]);
        if (child !== null) {
          HoboStatusParser.collectFromCard(child, page.items, seen);
        }
      }
    }
    const cardListInfo: Record<string, Object> | null = HoboJson.obj(data, 'cardlistInfo');
    let cursor: string = '';
    if (cardListInfo !== null) {
      cursor = HoboJson.firstNonEmpty([
        HoboJson.str(cardListInfo, 'since_id'),
        HoboJson.str(cardListInfo, 'max_id')
      ]);
    }
    if (cursor.length === 0 && page.items.length > 0) {
      cursor = 'page:' + (currentPage + 1).toString();
    }
    page.cursor = cursor.length > 0 ? cursor : null;
    page.hasMore = cursor.length > 0;
    return page;
  }

  private static collectFromCard(card: Record<string, Object>, into: HoboStatus[], seen: Set<string>): void {
    const mblog: Record<string, Object> | null = HoboJson.obj(card, 'mblog');
    if (mblog === null) {
      return;
    }
    const status: HoboStatus = HoboStatusParser.parseStatus(mblog);
    if (status.id.length === 0 || seen.has(status.id)) {
      return;
    }
    seen.add(status.id);
    into.push(status);
  }

  static parseStatusFeed(root: Record<string, Object>): HoboFeedPage {
    const page: HoboFeedPage = new HoboFeedPage();
    const data: Record<string, Object> | null = HoboJson.obj(root, 'data');
    if (data === null) {
      return page;
    }
    const statuses: Object[] = HoboJson.arr(data, 'statuses');
    for (let index = 0; index < statuses.length; index++) {
      const raw: Record<string, Object> | null = HoboJson.objFrom(statuses[index]);
      if (raw !== null) {
        page.items.push(HoboStatusParser.parseStatus(raw));
      }
    }
    const cursor: string = HoboJson.firstNonEmpty([
      HoboJson.str(data, 'max_id'),
      HoboJson.str(data, 'since_id')
    ]);
    page.cursor = cursor.length > 0 ? cursor : null;
    page.hasMore = cursor.length > 0;
    return page;
  }

  static parseComment(raw: Record<string, Object>): HoboComment {
    const comment: HoboComment = new HoboComment();
    comment.id = HoboJson.firstNonEmpty([HoboJson.str(raw, 'idstr'), HoboJson.str(raw, 'id')]);
    comment.text = HoboJson.str(raw, 'text');
    comment.textPlain = HoboJson.stripHtml(comment.text);
    comment.createdAt = HoboJson.str(raw, 'created_at');
    comment.likeCount = HoboJson.num(raw, 'like_count');
    if (comment.likeCount === 0) {
      comment.likeCount = HoboJson.num(raw, 'like_counts');
    }
    comment.liked = HoboJson.bool(raw, 'liked');
    comment.replyCount = HoboJson.num(raw, 'total_number');
    comment.totalNumber = comment.replyCount;
    comment.floor = HoboJson.num(raw, 'floor_number');
    comment.region = HoboJson.firstNonEmpty([
      HoboJson.str(raw, 'region_name'),
      HoboJson.str(raw, 'region')
    ]);
    let picUrl: string = HoboJson.firstNonEmpty([
      HoboJson.str(raw, 'pic'),
      HoboJson.str(raw, 'original_pic'),
      HoboJson.str(raw, 'large'),
      HoboJson.str(raw, 'pic_url'),
      HoboJson.str(raw, 'img_url'),
      HoboJson.str(raw, 'picUrl')
    ]);
    const imgTagIndex: number = picUrl.indexOf('<img');
    if (imgTagIndex >= 0) {
      const tagEnd: number = picUrl.indexOf('>', imgTagIndex);
      const tag: string = tagEnd > imgTagIndex ? picUrl.substring(imgTagIndex, tagEnd + 1) : picUrl;
      const src: string = HoboStatusParser.tagAttr(tag, 'src');
      picUrl = src;
    }
    picUrl = HoboStatusParser.normalizeImageUrl(picUrl);
    const picInfo: Record<string, Object> | null = HoboJson.obj(raw, 'pic_info');
    if (picUrl.length === 0 && picInfo !== null) {
      const parsedInfo: HoboPic = HoboStatusParser.parsePic(picInfo);
      picUrl = HoboJson.firstNonEmpty([
        parsedInfo.large,
        parsedInfo.url,
        HoboJson.str(picInfo, 'url'),
        HoboJson.str(picInfo, 'large'),
        HoboJson.str(picInfo, 'pic'),
        HoboJson.str(picInfo, 'original'),
        HoboJson.str(picInfo, 'pic_big'),
        HoboJson.str(picInfo, 'mw2000')
      ]);
    }
    if (picUrl.length === 0) {
      const picObj: Record<string, Object> | null = HoboJson.obj(raw, 'pic');
      if (picObj !== null) {
        const parsedObj: HoboPic = HoboStatusParser.parsePic(picObj);
        picUrl = HoboJson.firstNonEmpty([
          parsedObj.large,
          parsedObj.url,
          HoboJson.str(picObj, 'large'),
          HoboJson.str(picObj, 'url'),
          HoboJson.str(picObj, 'thumbnail')
        ]);
      }
    }
    picUrl = HoboStatusParser.normalizeImageUrl(picUrl);
    if (picUrl.length > 0) {
      const pic: HoboPic = new HoboPic();
      pic.url = picUrl;
      pic.large = picUrl;
      HoboStatusParser.addCommentPic(comment, pic);
    }
    const commentPics: Object[] = HoboJson.arr(raw, 'pics');
    for (let picIndex = 0; picIndex < commentPics.length; picIndex++) {
      const onePicRaw: Object = commentPics[picIndex];
      if (typeof onePicRaw === 'string' && onePicRaw.length > 0) {
        const pic: HoboPic = new HoboPic();
        pic.url = onePicRaw;
        pic.large = onePicRaw;
        HoboStatusParser.addCommentPic(comment, pic);
        continue;
      }
      const onePic: Record<string, Object> | null = HoboJson.objFrom(onePicRaw);
      if (onePic !== null) {
        HoboStatusParser.addCommentPic(comment, HoboStatusParser.parsePic(onePic));
      }
    }
    if (comment.pics.length === 0) {
      const picInfos: Record<string, Object> | null = HoboJson.obj(raw, 'pic_infos');
      const rawPicIds: Object | undefined = raw['pic_ids'];
      const picIds: Object[] = HoboJson.arr(raw, 'pic_ids');
      if (picIds.length === 0 && typeof rawPicIds === 'string' && rawPicIds.length > 0) {
        const pieces: string[] = rawPicIds.split(',');
        for (let pieceIndex = 0; pieceIndex < pieces.length; pieceIndex++) {
          const piece: string = pieces[pieceIndex].trim();
          if (piece.length > 0) {
            picIds.push(piece);
          }
        }
      }
      for (let idIndex = 0; idIndex < picIds.length; idIndex++) {
        const idValue: Object = picIds[idIndex];
        if (typeof idValue !== 'string' || idValue.length === 0) {
          continue;
        }
        let resolved: string = '';
        if (picInfos !== null) {
          const infoRaw: Object = picInfos[idValue];
          const info: Record<string, Object> | null = HoboJson.objFrom(infoRaw);
          if (info !== null) {
            resolved = HoboStatusParser.picInfoUrl(info);
          }
        }
        if (resolved.length === 0) {
          resolved = idValue.indexOf('.') >= 0 ?
            'https://wx1.sinaimg.cn/large/' + idValue :
            'https://wx1.sinaimg.cn/large/' + idValue + '.jpg';
        }
        const pic: HoboPic = new HoboPic();
        pic.pid = idValue;
        pic.url = resolved;
        pic.large = resolved;
        HoboStatusParser.addCommentPic(comment, pic);
      }
      if (comment.pics.length === 0 && picInfos !== null) {
        const infoKeys: string[] = Object.keys(picInfos);
        for (let keyIndex = 0; keyIndex < infoKeys.length; keyIndex++) {
          const infoRaw: Object = picInfos[infoKeys[keyIndex]];
          const info: Record<string, Object> | null = HoboJson.objFrom(infoRaw);
          if (info !== null) {
            const parsed: HoboPic = HoboStatusParser.parsePic(info);
            parsed.pid = infoKeys[keyIndex];
            HoboStatusParser.addCommentPic(comment, parsed);
          }
        }
      }
    }
    if (comment.pics.length === 0) {
      HoboStatusParser.extractCommentPicFromText(comment);
    }
    const userRaw: Record<string, Object> | null = HoboJson.obj(raw, 'user');
    if (userRaw !== null) {
      comment.user = HoboStatusParser.parseUser(userRaw);
    }
    const replyRaw: Record<string, Object> | null = HoboJson.obj(raw, 'reply_comment');
    if (replyRaw !== null) {
      comment.replies.push(HoboStatusParser.parseComment(replyRaw));
    }
    const commentsRaw: Object[] = HoboJson.arr(raw, 'comments');
    for (let index = 0; index < commentsRaw.length; index++) {
      const child: Record<string, Object> | null = HoboJson.objFrom(commentsRaw[index]);
      if (child !== null) {
        comment.replies.push(HoboStatusParser.parseComment(child));
      }
    }
    return comment;
  }

  static parseCommentPage(root: Record<string, Object>): HoboCommentPage {
    const page: HoboCommentPage = new HoboCommentPage();
    let data: Record<string, Object> | null = HoboJson.obj(root, 'data');
    let itemsRaw: Object[] = [];
    if (data !== null) {
      itemsRaw = HoboJson.arr(data, 'data');
      if (itemsRaw.length === 0) {
        itemsRaw = HoboJson.arr(data, 'comments');
      }
      page.totalNumber = HoboJson.num(data, 'total_number');
    }
    if (itemsRaw.length === 0) {
      const direct: Object[] = HoboJson.arr(root, 'data');
      if (direct.length > 0) {
        itemsRaw = direct;
      }
    }
    for (let index = 0; index < itemsRaw.length; index++) {
      const raw: Record<string, Object> | null = HoboJson.objFrom(itemsRaw[index]);
      if (raw !== null) {
        page.items.push(HoboStatusParser.parseComment(raw));
      }
    }
    const cursor: string = HoboJson.firstNonEmpty([
      data !== null ? HoboJson.str(data, 'max_id') : '',
      HoboJson.str(root, 'max_id')
    ]);
    const maxIdType: string = HoboJson.firstNonEmpty([
      data !== null ? HoboJson.str(data, 'max_id_type') : '',
      HoboJson.str(root, 'max_id_type')
    ]);
    page.cursor = cursor.length > 0 && cursor !== '0' ? cursor : null;
    page.maxIdType = maxIdType.length > 0 ? maxIdType : '0';
    page.hasMore = page.cursor !== null;
    return page;
  }

  static parseReplies(root: Record<string, Object>): HoboCommentPage {
    const page: HoboCommentPage = new HoboCommentPage();
    const data: Record<string, Object> | null = HoboJson.obj(root, 'data');
    let itemsRaw: Object[] = [];
    if (data !== null) {
      itemsRaw = HoboJson.arr(data, 'data');
      if (itemsRaw.length === 0) {
        itemsRaw = HoboJson.arr(data, 'comments');
      }
    }
    if (itemsRaw.length === 0) {
      itemsRaw = HoboJson.arr(root, 'data');
    }
    for (let index = 0; index < itemsRaw.length; index++) {
      const raw: Record<string, Object> | null = HoboJson.objFrom(itemsRaw[index]);
      if (raw !== null) {
        page.items.push(HoboStatusParser.parseComment(raw));
      }
    }
    const cursor: string = HoboJson.firstNonEmpty([
      HoboJson.str(root, 'max_id'),
      data !== null ? HoboJson.str(data, 'max_id') : ''
    ]);
    page.cursor = cursor.length > 0 && cursor !== '0' ? cursor : null;
    page.hasMore = page.cursor !== null;
    return page;
  }

  static parseHot(root: Record<string, Object>): HoboHotItem[] {
    const items: HoboHotItem[] = [];
    const data: Record<string, Object> | null = HoboJson.obj(root, 'data');
    if (data === null) {
      return items;
    }
    const cards: Object[] = HoboJson.arr(data, 'cards');
    for (let cardIndex = 0; cardIndex < cards.length; cardIndex++) {
      const card: Record<string, Object> | null = HoboJson.objFrom(cards[cardIndex]);
      if (card === null) {
        continue;
      }
      HoboStatusParser.collectHotCard(card, items);
      const group: Object[] = HoboJson.arr(card, 'card_group');
      for (let groupIndex = 0; groupIndex < group.length; groupIndex++) {
        const child: Record<string, Object> | null = HoboJson.objFrom(group[groupIndex]);
        if (child !== null) {
          HoboStatusParser.collectHotCard(child, items);
        }
      }
    }
    return items;
  }

  static parseDesktopHot(root: Record<string, Object>): HoboHotItem[] {
    const items: HoboHotItem[] = [];
    const data: Record<string, Object> | null = HoboJson.obj(root, 'data');
    if (data === null) {
      return items;
    }
    const realtime: Object[] = HoboJson.arr(data, 'realtime');
    for (let index = 0; index < realtime.length; index++) {
      const raw: Record<string, Object> | null = HoboJson.objFrom(realtime[index]);
      if (raw === null) {
        continue;
      }
      const item: HoboHotItem = new HoboHotItem();
      item.word = HoboJson.str(raw, 'word');
      const note: string = HoboJson.str(raw, 'note');
      item.description = note !== item.word ? note : '';
      item.num = HoboJson.num(raw, 'num');
      item.rank = HoboJson.num(raw, 'rank');
      item.category = HoboJson.str(raw, 'label_name');
      item.scheme = HoboJson.str(raw, 'word_scheme');
      if (item.word.length > 0) {
        items.push(item);
      }
    }
    return items;
  }

  private static collectHotCard(card: Record<string, Object>, into: HoboHotItem[]): void {
    const word: string = HoboJson.firstNonEmpty([
      HoboJson.str(card, 'word'),
      HoboJson.str(card, 'desc')
    ]);
    if (word.length === 0) {
      return;
    }
    const item: HoboHotItem = new HoboHotItem();
    item.word = word;
    item.description = HoboJson.str(card, 'description');
    item.num = HoboJson.num(card, 'num');
    item.rank = HoboJson.num(card, 'rank');
    item.category = HoboJson.str(card, 'category');
    item.scheme = HoboJson.str(card, 'scheme');
    into.push(item);
  }

  static parseMessages(root: Record<string, Object>): HoboMessage[] {
    const items: HoboMessage[] = [];
    const rawArray: Object[] = HoboJson.arr(root, 'data');
    for (let index = 0; index < rawArray.length; index++) {
      const raw: Record<string, Object> | null = HoboJson.objFrom(rawArray[index]);
      if (raw === null) {
        continue;
      }
      const message: HoboMessage = new HoboMessage();
      message.id = HoboJson.firstNonEmpty([HoboJson.str(raw, 'idstr'), HoboJson.str(raw, 'id')]);
      message.text = HoboJson.stripHtml(HoboJson.str(raw, 'text'));
      message.createdAt = HoboJson.str(raw, 'created_at');
      message.unread = HoboJson.bool(raw, 'unread');
      message.scheme = HoboJson.str(raw, 'scheme');
      const userRaw: Record<string, Object> | null = HoboJson.obj(raw, 'user');
      if (userRaw !== null) {
        message.user = HoboStatusParser.parseUser(userRaw);
      }
      const commentRaw: Record<string, Object> | null = HoboJson.obj(raw, 'comment');
      if (commentRaw !== null) {
        message.isComment = true;
        if (message.text.length === 0) {
          message.text = HoboJson.stripHtml(HoboJson.str(commentRaw, 'text'));
          message.createdAt = HoboJson.str(commentRaw, 'created_at');
          const commentUser: Record<string, Object> | null = HoboJson.obj(commentRaw, 'user');
          if (commentUser !== null) {
            message.user = HoboStatusParser.parseUser(commentUser);
          }
        }
      }
      const hasSource: boolean = HoboJson.str(raw, 'source').length > 0;
      const hasMid: boolean = HoboJson.str(raw, 'mid').length > 0 ||
        HoboJson.str(raw, 'idstr').length > 0;
      if (hasSource || hasMid) {
        message.status = HoboStatusParser.parseStatus(raw);
      }
      const scheme: string = message.scheme;
      const gidIndex: number = scheme.indexOf('gid=');
      if (gidIndex >= 0) {
        const end: number = scheme.indexOf('&', gidIndex);
        message.gid = end > gidIndex
          ? scheme.substring(gidIndex + 4, end)
          : scheme.substring(gidIndex + 4);
      }
      items.push(message);
    }
    return items;
  }

  static parseChatMessages(root: Record<string, Object>): HoboChatMessage[] {
    const items: HoboChatMessage[] = [];
    const data: Record<string, Object> | null = HoboJson.obj(root, 'data');
    if (data === null) {
      return items;
    }
    const msgs: Object[] = HoboJson.arr(data, 'msgs');
    for (let index = 0; index < msgs.length; index++) {
      const raw: Record<string, Object> | null = HoboJson.objFrom(msgs[index]);
      if (raw === null) {
        continue;
      }
      const message: HoboChatMessage = new HoboChatMessage();
      message.id = HoboJson.firstNonEmpty([HoboJson.str(raw, 'idstr'), HoboJson.str(raw, 'id')]);
      message.text = HoboJson.str(raw, 'text');
      message.createdAt = HoboJson.str(raw, 'created_at');
      message.fromUid = HoboJson.str(raw, 'from_uid');
      message.picUrl = HoboJson.str(raw, 'pic');
      items.push(message);
    }
    return items;
  }

  static parseSearchUsers(root: Record<string, Object>): HoboUser[] {
    const users: HoboUser[] = [];
    const data: Record<string, Object> | null = HoboJson.obj(root, 'data');
    if (data === null) {
      return users;
    }
    const cards: Object[] = HoboJson.arr(data, 'cards');
    for (let cardIndex = 0; cardIndex < cards.length; cardIndex++) {
      const card: Record<string, Object> | null = HoboJson.objFrom(cards[cardIndex]);
      if (card === null) {
        continue;
      }
      const userRaw: Record<string, Object> | null = HoboJson.obj(card, 'user');
      if (userRaw !== null) {
        users.push(HoboStatusParser.parseUser(userRaw));
      }
      const group: Object[] = HoboJson.arr(card, 'card_group');
      for (let groupIndex = 0; groupIndex < group.length; groupIndex++) {
        const child: Record<string, Object> | null = HoboJson.objFrom(group[groupIndex]);
        if (child === null) {
          continue;
        }
        const childUser: Record<string, Object> | null = HoboJson.obj(child, 'user');
        if (childUser !== null) {
          users.push(HoboStatusParser.parseUser(childUser));
        }
      }
    }
    return users;
  }

  static parseSuperTopics(root: Record<string, Object>): HoboSuperTopic[] {
    const result: HoboSuperTopic[] = [];
    const data: Record<string, Object> | null = HoboJson.obj(root, 'data');
    if (data === null) {
      return result;
    }
    const cards: Object[] = HoboJson.arr(data, 'cards');
    for (let cardIndex = 0; cardIndex < cards.length; cardIndex++) {
      const card: Record<string, Object> | null = HoboJson.objFrom(cards[cardIndex]);
      if (card === null) {
        continue;
      }
      HoboStatusParser.collectSuperTopic(card, result);
      const group: Object[] = HoboJson.arr(card, 'card_group');
      for (let groupIndex = 0; groupIndex < group.length; groupIndex++) {
        const child: Record<string, Object> | null = HoboJson.objFrom(group[groupIndex]);
        if (child !== null) {
          HoboStatusParser.collectSuperTopic(child, result);
        }
      }
    }
    return result;
  }

  private static collectSuperTopic(card: Record<string, Object>, into: HoboSuperTopic[]): void {
    const name: string = HoboJson.firstNonEmpty([
      HoboJson.str(card, 'title_sub'),
      HoboJson.str(card, 'title'),
      HoboJson.str(card, 'name')
    ]);
    if (name.length === 0) {
      return;
    }
    const topic: HoboSuperTopic = new HoboSuperTopic();
    topic.name = name;
    const scheme: string = HoboJson.firstNonEmpty([
      HoboJson.str(card, 'scheme'),
      HoboJson.str(card, 'url'),
      HoboJson.str(card, 'openurl')
    ]);
    const schemeContainer: string = HoboStatusParser.paramOf(scheme, 'containerid');
    topic.id = HoboJson.firstNonEmpty([
      HoboJson.str(card, 'id'),
      HoboJson.str(card, 'topic_id'),
      HoboJson.str(card, 'idstr'),
      schemeContainer.startsWith('100808') ? schemeContainer.substring(6) : ''
    ]);
    topic.description = HoboJson.firstNonEmpty([
      HoboJson.str(card, 'desc1'),
      HoboJson.str(card, 'desc2'),
      HoboJson.str(card, 'description')
    ]);
    topic.cover = HoboJson.firstNonEmpty([
      HoboJson.str(card, 'pic'),
      HoboJson.str(card, 'cover'),
      HoboJson.str(card, 'cover_image')
    ]);
    topic.memberCount = HoboJson.num(card, 'member_count');
    topic.checkedIn = HoboJson.bool(card, 'checkedin') || HoboJson.bool(card, 'checked_in');
    topic.containerId = HoboJson.firstNonEmpty([
      HoboJson.str(card, 'containerid'),
      schemeContainer,
      topic.id.length > 0 ? '100808' + topic.id : ''
    ]);
    into.push(topic);
  }

  private static paramOf(url: string, key: string): string {
    if (url.length === 0) {
      return '';
    }
    const token: string = key + '=';
    const start: number = url.indexOf(token);
    if (start < 0) {
      return '';
    }
    let value: string = url.substring(start + token.length);
    const amp: number = value.indexOf('&');
    if (amp >= 0) {
      value = value.substring(0, amp);
    }
    return value;
  }

  static parseEditHistory(root: Record<string, Object>): HoboFeedPage {
    const page: HoboFeedPage = new HoboFeedPage();
    const data: Record<string, Object> | null = HoboJson.obj(root, 'data');
    let list: Object[] = [];
    if (data !== null) {
      list = HoboJson.arr(data, 'list');
      if (list.length === 0) {
        list = HoboJson.arr(data, 'statuses');
      }
      if (list.length === 0) {
        list = HoboJson.arr(data, 'edit_list');
      }
    }
    if (list.length === 0) {
      list = HoboJson.arr(root, 'data');
    }
    for (let index = 0; index < list.length; index++) {
      const raw: Record<string, Object> | null = HoboJson.objFrom(list[index]);
      if (raw === null) {
        continue;
      }
      let statusRaw: Record<string, Object> | null = HoboJson.obj(raw, 'mblog');
      if (statusRaw === null) {
        statusRaw = HoboJson.obj(raw, 'status');
      }
      if (statusRaw !== null) {
        page.items.push(HoboStatusParser.parseStatus(statusRaw));
      } else if (HoboJson.str(raw, 'text').length > 0) {
        page.items.push(HoboStatusParser.parseStatus(raw));
      }
    }
    page.hasMore = page.items.length > 0;
    return page;
  }

  static parsePhotos(root: Record<string, Object>): HoboPhotoPage {
    const page: HoboPhotoPage = new HoboPhotoPage();
    const data: Record<string, Object> | null = HoboJson.obj(root, 'data');
    if (data === null) {
      return page;
    }
    const list: Object[] = HoboJson.arr(data, 'list');
    for (let index = 0; index < list.length; index++) {
      const raw: Record<string, Object> | null = HoboJson.objFrom(list[index]);
      if (raw === null) {
        continue;
      }
      const picInfo: Record<string, Object> | null = HoboJson.obj(raw, 'pic_info');
      let url: string = HoboJson.firstNonEmpty([
        HoboJson.str(raw, 'url'),
        HoboJson.str(raw, 'pic'),
        HoboJson.str(raw, 'large'),
        HoboJson.str(raw, 'original')
      ]);
      if (url.length === 0 && picInfo !== null) {
        url = HoboJson.firstNonEmpty([
          HoboJson.str(picInfo, 'url'),
          HoboJson.str(picInfo, 'large'),
          HoboJson.str(picInfo, 'pic')
        ]);
      }
      if (url.length > 0) {
        page.items.push(url);
      }
    }
    const cursor: string = HoboJson.firstNonEmpty([
      HoboJson.str(data, 'since_id'),
      HoboJson.str(data, 'sinceid')
    ]);
    page.cursor = cursor.length > 0 ? cursor : null;
    page.hasMore = page.cursor !== null;
    return page;
  }
}
