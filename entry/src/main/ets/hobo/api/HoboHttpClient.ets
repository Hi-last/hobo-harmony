import { http } from '@kit.NetworkKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { HoboConstants } from '../utils/HoboConstants';

const DOMAIN: number = 0x0102;

export class HoboApiError extends Error {
  status: number = 0;
  errno: string = '';
  rawBody: string = '';

  constructor(status: number, message: string) {
    super(message);
    this.name = 'HoboApiError';
    this.status = status;
  }
}

export class HoboHttpClient {
  static cookieSink: ((host: string, setCookies: string[]) => void) | null = null;

  static async get(host: string, path: string, cookie: string,
    extraHeaders: Record<string, string>): Promise<string> {
    return HoboHttpClient.send(http.RequestMethod.GET, host, path, null, cookie, extraHeaders);
  }

  static async postForm(host: string, path: string, form: Record<string, string>, cookie: string,
    extraHeaders: Record<string, string>, timeoutMs: number = 0): Promise<string> {
    const parts: string[] = [];
    const keys: string[] = Object.keys(form);
    for (let index = 0; index < keys.length; index++) {
      const key: string = keys[index];
      parts.push(encodeURIComponent(key) + '=' + encodeURIComponent(form[key]));
    }
    const headers: Record<string, string> = {};
    const extraKeys: string[] = Object.keys(extraHeaders);
    for (let index = 0; index < extraKeys.length; index++) {
      headers[extraKeys[index]] = extraHeaders[extraKeys[index]];
    }
    headers['Content-Type'] = 'application/x-www-form-urlencoded; charset=UTF-8';
    return HoboHttpClient.send(http.RequestMethod.POST, host, path, parts.join('&'), cookie, headers, timeoutMs);
  }

  static async postJson(host: string, path: string, body: string, cookie: string,
    extraHeaders: Record<string, string>): Promise<string> {
    const headers: Record<string, string> = {};
    const keys: string[] = Object.keys(extraHeaders);
    for (let index = 0; index < keys.length; index++) {
      headers[keys[index]] = extraHeaders[keys[index]];
    }
    headers['Content-Type'] = 'application/json; charset=utf-8';
    return HoboHttpClient.send(http.RequestMethod.POST, host, path, body, cookie, headers);
  }

  static async postMultipart(host: string, path: string, fields: Record<string, string>,
    filePath: string, fileField: string, fileName: string, mime: string,
    cookie: string, extraHeaders: Record<string, string>): Promise<string> {
    const headers: Record<string, string> = {
      'User-Agent': HoboConstants.MOBILE_UA,
      'Accept': 'application/json',
      'Referer': 'https://' + host + '/'
    };
    const extraKeys: string[] = Object.keys(extraHeaders);
    for (let index = 0; index < extraKeys.length; index++) {
      headers[extraKeys[index]] = extraHeaders[extraKeys[index]];
    }
    if (cookie.length > 0) {
      headers['Cookie'] = cookie;
    }
    headers['Content-Type'] = 'multipart/form-data';
    const parts: http.MultiFormData[] = [];
    const fieldKeys: string[] = Object.keys(fields);
    for (let index = 0; index < fieldKeys.length; index++) {
      const key: string = fieldKeys[index];
      const part: http.MultiFormData = {
        name: key,
        contentType: 'text/plain',
        data: fields[key]
      };
      parts.push(part);
    }
    const filePart: http.MultiFormData = {
      name: fileField,
      contentType: mime,
      filePath: filePath,
      remoteFileName: fileName
    };
    parts.push(filePart);
    const url: string = 'https://' + host + path;
    const options: http.HttpRequestOptions = {
      method: http.RequestMethod.POST,
      header: headers,
      expectDataType: http.HttpDataType.STRING,
      connectTimeout: HoboConstants.CONNECT_TIMEOUT,
      readTimeout: HoboConstants.READ_TIMEOUT,
      multiFormDataList: parts
    };
    const request: http.HttpRequest = http.createHttp();
    try {
      const response: http.HttpResponse = await request.request(url, options);
      HoboHttpClient.collectCookies(host, response);
      let text: string = '';
      if (typeof response.result === 'string') {
        text = response.result;
      } else {
        text = JSON.stringify(response.result);
      }
      if (response.responseCode >= 200 && response.responseCode < 300) {
        return text;
      }
      throw new HoboApiError(response.responseCode, HoboHttpClient.messageFrom(text, response.responseCode));
    } catch (error) {
      if (error instanceof HoboApiError) {
        throw error;
      }
      const err: BusinessError = error as BusinessError;
      throw new HoboApiError(0, err.message ?? 'Network error');
    } finally {
      request.destroy();
    }
  }

  private static async send(method: http.RequestMethod, host: string, path: string, body: string | null,
    cookie: string, extraHeaders: Record<string, string>, timeoutMs: number = 0): Promise<string> {
    const url: string = 'https://' + host + path;
    const headers: Record<string, string> = {
      'User-Agent': HoboConstants.MOBILE_UA,
      'Accept': 'application/json',
      'Referer': 'https://' + host + '/'
    };
    const extraKeys: string[] = Object.keys(extraHeaders);
    for (let index = 0; index < extraKeys.length; index++) {
      headers[extraKeys[index]] = extraHeaders[extraKeys[index]];
    }
    if (cookie.length > 0) {
      headers['Cookie'] = cookie;
    }
    const options: http.HttpRequestOptions = {
      method: method,
      header: headers,
      expectDataType: http.HttpDataType.STRING,
      connectTimeout: timeoutMs > 0 ? timeoutMs : HoboConstants.CONNECT_TIMEOUT,
      readTimeout: timeoutMs > 0 ? timeoutMs : HoboConstants.READ_TIMEOUT
    };
    if (body !== null) {
      options.extraData = body;
    }
    const request: http.HttpRequest = http.createHttp();
    try {
      const response: http.HttpResponse = await request.request(url, options);
      HoboHttpClient.collectCookies(host, response);
      let text: string = '';
      if (typeof response.result === 'string') {
        text = response.result;
      } else {
        text = JSON.stringify(response.result);
      }
      if (response.responseCode >= 200 && response.responseCode < 300) {
        return text;
      }
      throw new HoboApiError(response.responseCode, HoboHttpClient.messageFrom(text, response.responseCode));
    } catch (error) {
      if (error instanceof HoboApiError) {
        throw error;
      }
      const err: BusinessError = error as BusinessError;
      hilog.error(DOMAIN, 'HoboHttpClient', 'request %{public}s failed: %{public}s', path, err.message);
      throw new HoboApiError(0, err.message ?? 'Network error');
    } finally {
      request.destroy();
    }
  }

  private static collectCookies(host: string, response: http.HttpResponse): void {
    const sink: ((host: string, setCookies: string[]) => void) | null = HoboHttpClient.cookieSink;
    if (sink === null) {
      return;
    }
    try {
      const headers: Record<string, string> = response.header as Record<string, string>;
      const keys: string[] = Object.keys(headers);
      const cookies: string[] = [];
      for (let index = 0; index < keys.length; index++) {
        if (keys[index].toLowerCase() !== 'set-cookie') {
          continue;
        }
        const value: Object = headers[keys[index]];
        if (typeof value === 'string') {
          cookies.push(value);
        } else if (Array.isArray(value)) {
          const items: Object[] = value as Object[];
          for (let itemIndex = 0; itemIndex < items.length; itemIndex++) {
            const item: Object = items[itemIndex];
            if (typeof item === 'string') {
              cookies.push(item);
            }
          }
        }
      }
      if (cookies.length > 0) {
        sink(host, cookies);
      }
    } catch (error) {
      return;
    }
  }

  private static messageFrom(text: string, status: number): string {
    if (text.length > 0) {
      try {
        const parsed: Record<string, string> = JSON.parse(text) as Record<string, string>;
        const message: string = parsed['msg'] ?? parsed['message'] ?? '';
        if (message.length > 0) {
          return message;
        }
      } catch (error) {
        return text;
      }
    }
    return 'HTTP ' + status.toString();
  }
}
