import { HoboConstants } from '../utils/HoboConstants';

export class HoboCookieJar {
  static parseHeader(header: string): string[] {
    const lines: string[] = header.split(';');
    const result: string[] = [];
    for (let index = 0; index < lines.length; index++) {
      const line: string = lines[index].trim();
      if (line.length > 0 && line.indexOf('=') > 0) {
        result.push(line);
      }
    }
    return result;
  }

  static joinHeader(lines: string[]): string {
    return lines.join('; ');
  }

  static seed(header: string, domain: string = HoboConstants.DOMAIN_WEIBO_CN): Record<string, string> {
    const lines: string[] = HoboCookieJar.parseHeader(header);
    const table: Record<string, string> = {};
    if (lines.length > 0) {
      table[domain] = lines.join('\n');
    }
    return table;
  }

  static absorb(table: Record<string, string>, host: string, setCookies: string[]): Record<string, string> {
    if (setCookies.length === 0) {
      return table;
    }
    const out: Record<string, string> = {};
    const keys: string[] = Object.keys(table);
    for (let index = 0; index < keys.length; index++) {
      out[keys[index]] = table[keys[index]];
    }
    for (let cookieIndex = 0; cookieIndex < setCookies.length; cookieIndex++) {
      const raw: string = setCookies[cookieIndex];
      const parts: string[] = raw.split(';');
      if (parts.length === 0) {
        continue;
      }
      const pair: string = parts[0].trim();
      const equals: number = pair.indexOf('=');
      if (equals <= 0) {
        continue;
      }
      const name: string = pair.substring(0, equals).trim();
      const value: string = pair.substring(equals + 1).trim();
      let domain: string = '';
      for (let partIndex = 1; partIndex < parts.length; partIndex++) {
        const attr: string = parts[partIndex].trim();
        if (attr.toLowerCase().startsWith('domain=')) {
          let bare: string = attr.substring('domain='.length).trim();
          while (bare.startsWith('.')) {
            bare = bare.substring(1);
          }
          if (bare.length > 0) {
            domain = '.' + bare;
          }
          break;
        }
      }
      if (domain.length === 0) {
        domain = '.' + host;
      }
      let expired: boolean = value.length === 0;
      for (let attrIndex = 1; attrIndex < parts.length; attrIndex++) {
        const attr: string = parts[attrIndex].trim();
        const lower: string = attr.toLowerCase();
        if (lower.startsWith('max-age=')) {
          const seconds: number = Number.parseInt(attr.substring('max-age='.length), 10);
          if (!Number.isNaN(seconds) && seconds <= 0) {
            expired = true;
          }
        }
        if (lower.startsWith('expires=') && attr.indexOf('1970') >= 0) {
          expired = true;
        }
      }
      const existingRaw: string = out[domain] ?? '';
      const existing: string[] = existingRaw.length > 0 ? existingRaw.split('\n') : [];
      const kept: string[] = [];
      for (let lineIndex = 0; lineIndex < existing.length; lineIndex++) {
        const line: string = existing[lineIndex].trim();
        if (line.length === 0) {
          continue;
        }
        const lineEquals: number = line.indexOf('=');
        const lineName: string = lineEquals > 0 ? line.substring(0, lineEquals).trim() : '';
        if (lineName.toLowerCase() !== name.toLowerCase()) {
          kept.push(line);
        }
      }
      if (!expired) {
        kept.push(name + '=' + value);
      }
      out[domain] = kept.join('\n');
    }
    return out;
  }

  static headerFor(table: Record<string, string>, host: string): string {
    const merged: Record<string, string> = HoboCookieJar.mergeMatched(table, host);
    return HoboCookieJar.recordToHeader(merged);
  }

  static authHeaderFor(table: Record<string, string>, host: string): string {
    const merged: Record<string, string> = HoboCookieJar.mergeMatched(table, host);
    const keys: string[] = ['SUB', 'SUBP'];
    for (let index = 0; index < keys.length; index++) {
      const key: string = keys[index];
      const current: string = merged[key] ?? '';
      if (current.length > 0) {
        continue;
      }
      const domains: string[] = Object.keys(table);
      for (let domainIndex = 0; domainIndex < domains.length; domainIndex++) {
        const domain: string = domains[domainIndex];
        if (!HoboCookieJar.isWeibo(domain) || HoboCookieJar.matches(domain, host)) {
          continue;
        }
        const value: string = HoboCookieJar.cookieValue(table, domain, key);
        if (value.length > 0) {
          merged[key] = value;
          break;
        }
      }
    }
    return HoboCookieJar.recordToHeader(merged);
  }

  static desktopAuthHeaderFor(table: Record<string, string>, host: string): string {
    const merged: Record<string, string> = HoboCookieJar.mergeMatched(table, host);
    const keys: string[] = ['SUB', 'SUBP', 'ALF'];
    for (let index = 0; index < keys.length; index++) {
      const key: string = keys[index];
      const current: string = merged[key] ?? '';
      if (current.length > 0) {
        continue;
      }
      const domains: string[] = Object.keys(table);
      for (let domainIndex = 0; domainIndex < domains.length; domainIndex++) {
        const domain: string = domains[domainIndex];
        if (!HoboCookieJar.isWeibo(domain) || HoboCookieJar.matches(domain, host)) {
          continue;
        }
        const value: string = HoboCookieJar.cookieValue(table, domain, key);
        if (value.length > 0) {
          merged[key] = value;
          break;
        }
      }
    }
    return HoboCookieJar.recordToHeader(merged);
  }

  static cookieValue(table: Record<string, string>, host: string, name: string): string {
    const matched: string[] = HoboCookieJar.matchedDomains(table, host);
    let found: string = '';
    for (let domainIndex = 0; domainIndex < matched.length; domainIndex++) {
      const lines: string[] = (table[matched[domainIndex]] ?? '').split('\n');
      for (let lineIndex = 0; lineIndex < lines.length; lineIndex++) {
        const line: string = lines[lineIndex].trim();
        const equals: number = line.indexOf('=');
        if (equals <= 0) {
          continue;
        }
        if (line.substring(0, equals).trim().toLowerCase() === name.toLowerCase()) {
          found = line.substring(equals + 1).trim();
        }
      }
    }
    return found;
  }

  static matches(domain: string, host: string): boolean {
    let bare: string = domain;
    while (bare.startsWith('.')) {
      bare = bare.substring(1);
    }
    const normalizedHost: string = host.toLowerCase();
    const normalizedBare: string = bare.toLowerCase();
    return normalizedHost === normalizedBare || normalizedHost.endsWith(domain.toLowerCase());
  }

  static isWeibo(host: string): boolean {
    const value: string = host.toLowerCase();
    return value === 'weibo.cn' || value.endsWith('.weibo.cn') ||
      value === 'weibo.com' || value.endsWith('.weibo.com') ||
      value === 'sina.cn' || value.endsWith('.sina.cn');
  }

  private static matchedDomains(table: Record<string, string>, host: string): string[] {
    const matched: string[] = [];
    const domains: string[] = Object.keys(table);
    for (let index = 0; index < domains.length; index++) {
      if (HoboCookieJar.matches(domains[index], host)) {
        matched.push(domains[index]);
      }
    }
    matched.sort((a: string, b: string): number => a.length - b.length);
    return matched;
  }

  private static mergeMatched(table: Record<string, string>, host: string): Record<string, string> {
    const merged: Record<string, string> = {};
    const matched: string[] = HoboCookieJar.matchedDomains(table, host);
    for (let domainIndex = 0; domainIndex < matched.length; domainIndex++) {
      const lines: string[] = (table[matched[domainIndex]] ?? '').split('\n');
      for (let lineIndex = 0; lineIndex < lines.length; lineIndex++) {
        const line: string = lines[lineIndex].trim();
        const equals: number = line.indexOf('=');
        if (equals <= 0) {
          continue;
        }
        merged[line.substring(0, equals).trim()] = line.substring(equals + 1).trim();
      }
    }
    return merged;
  }

  private static recordToHeader(record: Record<string, string>): string {
    const lines: string[] = [];
    const keys: string[] = Object.keys(record);
    for (let index = 0; index < keys.length; index++) {
      const value: string = record[keys[index]];
      if (value.length > 0) {
        lines.push(keys[index] + '=' + value);
      }
    }
    return lines.join('; ');
  }
}
