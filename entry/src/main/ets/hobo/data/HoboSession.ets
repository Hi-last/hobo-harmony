import { HoboSessionData } from './HoboModels';

export class HoboSession {
  private static current: HoboSessionData | null = null;
  private static visitorCookie: string = '';
  private static guest: boolean = false;

  static setCurrent(session: HoboSessionData): void {
    HoboSession.current = session;
    HoboSession.guest = false;
  }

  static getCurrent(): HoboSessionData | null {
    return HoboSession.current;
  }

  static setVisitor(cookie: string): void {
    HoboSession.visitorCookie = cookie;
  }

  static getVisitor(): string {
    return HoboSession.visitorCookie;
  }

  static setGuest(value: boolean): void {
    HoboSession.guest = value;
  }

  static isGuest(): boolean {
    return HoboSession.guest;
  }

  static hasSession(): boolean {
    const session: HoboSessionData | null = HoboSession.current;
    return session !== null && session.cookie.length > 0;
  }

  static cookie(): string {
    const session: HoboSessionData | null = HoboSession.current;
    if (session !== null && session.cookie.length > 0) {
      return session.cookie;
    }
    return HoboSession.visitorCookie;
  }

  static uid(): string {
    const session: HoboSessionData | null = HoboSession.current;
    if (session === null) {
      return '';
    }
    return session.uid;
  }

  static clear(): void {
    HoboSession.current = null;
    HoboSession.guest = false;
  }
}
