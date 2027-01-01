export class HoboEmptyRouteParam {
}

export class HoboStatusRouteParam {
  id: string = '';

  constructor(id: string) {
    this.id = id;
  }
}

export class HoboProfileRouteParam {
  uid: string = '';

  constructor(uid: string) {
    this.uid = uid;
  }
}

export class HoboSearchRouteParam {
  keyword: string = '';

  constructor(keyword: string) {
    this.keyword = keyword;
  }
}

export class HoboImageViewerRouteParam {
  urls: string[] = [];
  index: number = 0;

  constructor(urls: string[], index: number = 0) {
    this.urls = urls;
    this.index = index;
  }
}

export class HoboVideoRouteParam {
  url: string = '';
  cover: string = '';
  title: string = '';
  hdUrl: string = '';
  sdUrl: string = '';

  constructor(url: string, cover: string = '', title: string = '',
    hdUrl: string = '', sdUrl: string = '') {
    this.url = url;
    this.cover = cover;
    this.title = title;
    this.hdUrl = hdUrl;
    this.sdUrl = sdUrl;
  }
}

export class HoboChatRouteParam {
  uid: string = '';
  gid: string = '';
  name: string = '';
  avatar: string = '';

  constructor(uid: string = '', gid: string = '', name: string = '', avatar: string = '') {
    this.uid = uid;
    this.gid = gid;
    this.name = name;
    this.avatar = avatar;
  }
}

export class HoboEditHistoryRouteParam {
  mid: string = '';
  title: string = '';

  constructor(mid: string, title: string = '') {
    this.mid = mid;
    this.title = title;
  }
}

export class HoboRelationsRouteParam {
  uid: string = '';
  kind: string = 'following';
  name: string = '';

  constructor(uid: string, kind: string = 'following', name: string = '') {
    this.uid = uid;
    this.kind = kind;
    this.name = name;
  }
}

export class HoboTopicRouteParam {
  id: string = '';
  name: string = '';
  containerId: string = '';

  constructor(id: string, name: string, containerId: string) {
    this.id = id;
    this.name = name;
    this.containerId = containerId;
  }
}

export class HoboRepliesRouteParam {
  statusId: string = '';
  mid: string = '';
  cid: string = '';
  name: string = '';
  text: string = '';
  avatar: string = '';

  constructor(statusId: string, mid: string, cid: string, name: string = '',
    text: string = '', avatar: string = '') {
    this.statusId = statusId;
    this.mid = mid;
    this.cid = cid;
    this.name = name;
    this.text = text;
    this.avatar = avatar;
  }
}

export class HoboWebRouteParam {
  url: string = '';
  title: string = '';

  constructor(url: string, title: string = '') {
    this.url = url;
    this.title = title;
  }
}

export class HoboRepostRouteParam {
  id: string = '';
  mid: string = '';
  author: string = '';
  text: string = '';

  constructor(id: string, mid: string = '', author: string = '', text: string = '') {
    this.id = id;
    this.mid = mid;
    this.author = author;
    this.text = text;
  }
}

export class HoboLoginRouteParam {
  addAccount: boolean = false;

  constructor(addAccount: boolean = false) {
    this.addAccount = addAccount;
  }
}
