export class HoboTextSegment {
  kind: string = 'text';
  text: string = '';
  url: string = '';
}

export class HoboHtmlParser {
  static parse(html: string): HoboTextSegment[] {
    const segments: HoboTextSegment[] = [];
    let index: number = 0;
    while (index < html.length) {
      const linkStart: number = html.indexOf('<a', index);
      const imageStart: number = html.indexOf('<img', index);
      let next: number = -1;
      if (linkStart >= 0 && imageStart >= 0) {
        next = linkStart < imageStart ? linkStart : imageStart;
      } else if (linkStart >= 0) {
        next = linkStart;
      } else if (imageStart >= 0) {
        next = imageStart;
      }
      if (next < 0) {
        HoboHtmlParser.pushText(segments, html.substring(index));
        break;
      }
      if (next > index) {
        HoboHtmlParser.pushText(segments, html.substring(index, next));
      }
      if (next === imageStart) {
        const tagEnd: number = html.indexOf('>', imageStart);
        if (tagEnd < 0) {
          break;
        }
        const tag: string = html.substring(imageStart, tagEnd + 1);
        const segment: HoboTextSegment = new HoboTextSegment();
        segment.kind = 'emoji';
        segment.url = HoboHtmlParser.normalizeUrl(HoboHtmlParser.attr(tag, 'src'));
        segment.text = HoboHtmlParser.attr(tag, 'alt');
        if (segment.text.length === 0) {
          segment.text = '[表情]';
        }
        segments.push(segment);
        index = tagEnd + 1;
        continue;
      }
      const openEnd: number = html.indexOf('>', linkStart);
      if (openEnd < 0) {
        break;
      }
      const openTag: string = html.substring(linkStart, openEnd + 1);
      const closeStart: number = html.indexOf('</a>', openEnd + 1);
      if (closeStart < 0) {
        HoboHtmlParser.pushText(segments, html.substring(openEnd + 1));
        break;
      }
      const inner: string = html.substring(openEnd + 1, closeStart);
      if (inner.indexOf('<img') >= 0) {
        const href: string = HoboHtmlParser.attr(openTag, 'href');
        const innerSegments: HoboTextSegment[] = HoboHtmlParser.parse(inner);
        for (let innerIndex = 0; innerIndex < innerSegments.length; innerIndex++) {
          const innerSegment: HoboTextSegment = innerSegments[innerIndex];
          if (innerSegment.kind === 'text' && href.length > 0) {
            innerSegment.kind = 'link';
            innerSegment.url = href;
          }
          segments.push(innerSegment);
        }
      } else {
        const segment: HoboTextSegment = new HoboTextSegment();
        segment.kind = 'link';
        segment.url = HoboHtmlParser.attr(openTag, 'href');
        segment.text = HoboHtmlParser.stripTags(inner);
        if (segment.text.length > 0) {
          segments.push(segment);
        }
      }
      index = closeStart + 4;
    }
    return segments;
  }

  private static pushText(segments: HoboTextSegment[], raw: string): void {
    const text: string = HoboHtmlParser.stripTags(raw);
    if (text.length === 0) {
      return;
    }
    const segment: HoboTextSegment = new HoboTextSegment();
    segment.kind = 'text';
    segment.text = text;
    segments.push(segment);
  }

  private static stripTags(raw: string): string {
    let text: string = raw.replace(/<br\s*\/?>/gi, '\n');
    text = text.replace(/<[^>]+>/g, '');
    text = text.replace(/&nbsp;/g, ' ');
    text = text.replace(/&amp;/g, '&');
    text = text.replace(/&lt;/g, '<');
    text = text.replace(/&gt;/g, '>');
    text = text.replace(/&quot;/g, '"');
    text = text.replace(/&#39;/g, '\'');
    return text;
  }

  private static normalizeUrl(url: string): string {
    if (url.startsWith('//')) {
      return 'https:' + url;
    }
    if (url.startsWith('http://')) {
      return 'https://' + url.substring(7);
    }
    return url;
  }

  private static attr(tag: string, name: string): string {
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
}
