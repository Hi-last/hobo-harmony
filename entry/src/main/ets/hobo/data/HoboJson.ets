export class HoboJson {
  static obj(record: Record<string, Object>, key: string): Record<string, Object> | null {
    const value: Object | undefined = record[key];
    return HoboJson.objFrom(value);
  }

  static objFrom(value: Object | undefined): Record<string, Object> | null {
    if (value === undefined || value === null) {
      return null;
    }
    if (typeof value !== 'object') {
      return null;
    }
    if (Array.isArray(value)) {
      return null;
    }
    return value as Record<string, Object>;
  }

  static arr(record: Record<string, Object>, key: string): Object[] {
    const value: Object | undefined = record[key];
    if (value === undefined || value === null) {
      return [];
    }
    if (Array.isArray(value)) {
      return value as Object[];
    }
    return [];
  }

  static str(record: Record<string, Object>, key: string, fallback: string = ''): string {
    const value: Object | undefined = record[key];
    if (typeof value === 'string') {
      return value;
    }
    if (typeof value === 'number') {
      return value.toString();
    }
    if (typeof value === 'boolean') {
      return value ? 'true' : 'false';
    }
    return fallback;
  }

  static num(record: Record<string, Object>, key: string, fallback: number = 0): number {
    const value: Object | undefined = record[key];
    if (typeof value === 'number') {
      return value;
    }
    if (typeof value === 'string') {
      const parsed: number = Number.parseFloat(value);
      if (!Number.isNaN(parsed)) {
        return parsed;
      }
    }
    if (typeof value === 'boolean') {
      return value ? 1 : 0;
    }
    return fallback;
  }

  static bool(record: Record<string, Object>, key: string, fallback: boolean = false): boolean {
    const value: Object | undefined = record[key];
    if (typeof value === 'boolean') {
      return value;
    }
    if (typeof value === 'number') {
      return value !== 0;
    }
    if (typeof value === 'string') {
      return value === 'true' || value === '1';
    }
    return fallback;
  }

  static stripHtml(value: string): string {
    let text: string = value;
    text = text.replace(/<br\s*\/?>/gi, '\n');
    text = text.replace(/<[^>]+>/g, '');
    text = text.replace(/&nbsp;/g, ' ');
    text = text.replace(/&amp;/g, '&');
    text = text.replace(/&lt;/g, '<');
    text = text.replace(/&gt;/g, '>');
    text = text.replace(/&quot;/g, '"');
    text = text.replace(/&#39;/g, '\'');
    return text.trim();
  }

  static firstNonEmpty(values: string[]): string {
    for (let index = 0; index < values.length; index++) {
      if (values[index].length > 0) {
        return values[index];
      }
    }
    return '';
  }
}
