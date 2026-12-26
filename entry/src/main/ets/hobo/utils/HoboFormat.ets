export class HoboFormat {
  static compactNumber(value: number): string {
    if (value >= 100000000) {
      return (value / 100000000).toFixed(1) + '亿';
    }
    if (value >= 10000) {
      return (value / 10000).toFixed(1) + '万';
    }
    if (value >= 1000) {
      return (value / 1000).toFixed(1) + 'k';
    }
    return value.toString();
  }

  static pad2(value: number): string {
    return value < 10 ? '0' + value.toString() : value.toString();
  }

  static relativeTime(value: string): string {
    const text: string = value.trim();
    if (text.length === 0) {
      return '';
    }
    const stamp: number = Date.parse(text);
    if (!isNaN(stamp)) {
      const now: number = Date.now();
      const diff: number = now - stamp;
      if (diff >= 0 && diff < 60000) {
        return '刚刚';
      }
      if (diff >= 60000 && diff < 3600000) {
        return Math.floor(diff / 60000).toString() + '分钟前';
      }
      if (diff >= 3600000 && diff < 86400000) {
        return Math.floor(diff / 3600000).toString() + '小时前';
      }
      const date: Date = new Date(stamp);
      return HoboFormat.pad2(date.getMonth() + 1) + '-' + HoboFormat.pad2(date.getDate()) +
        ' ' + HoboFormat.pad2(date.getHours()) + ':' + HoboFormat.pad2(date.getMinutes());
    }
    if (text.indexOf('分钟前') >= 0 || text.indexOf('小时前') >= 0 ||
      text.indexOf('秒前') >= 0 || text.indexOf('昨天') >= 0 || text.indexOf('今天') >= 0) {
      return text;
    }
    if (text.length >= 16 && text.indexOf('-') > 0) {
      return text.substring(0, 16);
    }
    if (text.length >= 10) {
      return text.substring(0, 10);
    }
    return text;
  }

  static clockTime(value: string): string {
    const text: string = value.trim();
    if (text.length === 0) {
      return '';
    }
    const stamp: number = Date.parse(text);
    if (isNaN(stamp)) {
      return '';
    }
    const now: number = Date.now();
    const diff: number = now - stamp;
    if (diff < 0 || diff >= 86400000) {
      return '';
    }
    const date: Date = new Date(stamp);
    return HoboFormat.pad2(date.getHours()) + ':' + HoboFormat.pad2(date.getMinutes());
  }

  static metaLine(value: string, source: string, region: string): string {
    const parts: string[] = [];
    const relative: string = HoboFormat.relativeTime(value);
    if (relative.length > 0) {
      parts.push(relative);
    }
    const clock: string = HoboFormat.clockTime(value);
    if (clock.length > 0) {
      parts.push(clock);
    }
    if (source.length > 0) {
      parts.push(source);
    }
    if (region.length > 0) {
      parts.push(region.indexOf('发布于') === 0 ? region : '发布于 ' + region);
    }
    return parts.join(' · ');
  }

  static sourceText(value: string): string {
    if (value.length === 0) {
      return '';
    }
    return '来自 ' + value;
  }

  static truncate(value: string, max: number): string {
    if (value.length <= max) {
      return value;
    }
    return value.substring(0, max) + '…';
  }
}
