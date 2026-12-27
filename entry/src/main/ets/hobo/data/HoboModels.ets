export class HoboConfig {
  uid: string = '';
  st: string = '';
  login: boolean = false;
}

export class HoboConfigEnvelope {
  ok: number = 0;
  msg: string = '';
  data: HoboConfig = new HoboConfig();
}

export class HoboVisitorData {
  sub: string = '';
  subp: string = '';
}

export class HoboVisitorEnvelope {
  data: HoboVisitorData = new HoboVisitorData();
}

export class HoboUser {
  id: string = '';
  idstr: string = '';
  screenName: string = '';
  name: string = '';
  avatar: string = '';
  avatarLarge: string = '';
  description: string = '';
  followersCount: number = 0;
  friendsCount: number = 0;
  statusesCount: number = 0;
  verified: boolean = false;
  verifiedReason: string = '';
  following: boolean = false;
  gender: string = '';
  coverImage: string = '';
  remark: string = '';
}

export class HoboAccount {
  uid: string = '';
  name: string = '';
  avatar: string = '';
  cookie: string = '';
  cookies: Record<string, string> = {};
}

export class HoboSessionData {
  cookie: string = '';
  uid: string = '';
  cookies: Record<string, string> = {};
  savedAt: number = 0;
  heartbeatAt: number = 0;
}

export class HoboPic {
  pid: string = '';
  url: string = '';
  large: string = '';
  width: number = 0;
  height: number = 0;
}

export class HoboMediaInfo {
  streamUrl: string = '';
  streamUrlHd: string = '';
  mp4_720p: string = '';
  coverUrl: string = '';
  duration: number = 0;
}

export class HoboStatus {
  id: string = '';
  mid: string = '';
  text: string = '';
  textPlain: string = '';
  createdAt: string = '';
  source: string = '';
  region: string = '';
  user: HoboUser = new HoboUser();
  pics: HoboPic[] = [];
  media: HoboMediaInfo = new HoboMediaInfo();
  commentsCount: number = 0;
  repostsCount: number = 0;
  attitudesCount: number = 0;
  liked: boolean = false;
  favorited: boolean = false;
  isLongText: boolean = false;
  retweeted: HoboStatus | null = null;
  visible: string = '';
}

export class HoboFeedPage {
  items: HoboStatus[] = [];
  cursor: string | null = null;
  hasMore: boolean = true;
  rawCount: number = 0;
  skipped: number = 0;
  repeated: boolean = false;
}

export class HoboComment {
  id: string = '';
  text: string = '';
  textPlain: string = '';
  createdAt: string = '';
  user: HoboUser = new HoboUser();
  likeCount: number = 0;
  liked: boolean = false;
  replies: HoboComment[] = [];
  replyCount: number = 0;
  totalNumber: number = 0;
  floor: number = 0;
  region: string = '';
  pics: HoboPic[] = [];
}

export class HoboCommentPage {
  items: HoboComment[] = [];
  cursor: string | null = null;
  maxIdType: string = '0';
  totalNumber: number = 0;
  hasMore: boolean = true;
}

export class HoboPage<T> {
  items: T[] = [];
  cursor: string | null = null;
  hasMore: boolean = true;
}

export class HoboHotItem {
  word: string = '';
  description: string = '';
  num: number = 0;
  rank: number = 0;
  category: string = '';
  scheme: string = '';
}

export class HoboMessage {
  id: string = '';
  text: string = '';
  createdAt: string = '';
  user: HoboUser = new HoboUser();
  unread: boolean = false;
  scheme: string = '';
  gid: string = '';
  status: HoboStatus | null = null;
  isComment: boolean = false;
}

export class HoboChatMessage {
  id: string = '';
  text: string = '';
  createdAt: string = '';
  fromUid: string = '';
  picUrl: string = '';
  isMine: boolean = false;
}

export class HoboSearchUserPage {
  items: HoboUser[] = [];
  hasMore: boolean = true;
}

export class HoboFeedSnapshot {
  owner: string = '';
  tab: string = '';
  items: HoboStatus[] = [];
  cursor: string | null = null;
  anchorId: string = '';
  offset: number = 0;
  savedAt: number = 0;
}

export class HoboSuperTopic {
  id: string = '';
  name: string = '';
  description: string = '';
  cover: string = '';
  memberCount: number = 0;
  checkedIn: boolean = false;
  containerId: string = '';
}

export class HoboEditVersion {
  status: HoboStatus = new HoboStatus();
  editedAt: string = '';
  editorName: string = '';
}

export class HoboFavoriteResult {
  favorited: boolean = false;
  syncError: string = '';
}

export class HoboPhotoPage {
  items: string[] = [];
  cursor: string | null = null;
  hasMore: boolean = true;
}

export class HoboGroup {
  title: string = '';
  gid: string = '';

  constructor(title: string, gid: string) {
    this.title = title;
    this.gid = gid;
  }
}
