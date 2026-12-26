export class HoboArrayDataSource<T> implements IDataSource {
  private listeners: DataChangeListener[] = [];
  private data: T[] = [];

  totalCount(): number {
    return this.data.length;
  }

  getData(index: number): T {
    return this.data[index];
  }

  registerDataChangeListener(listener: DataChangeListener): void {
    if (this.listeners.indexOf(listener) < 0) {
      this.listeners.push(listener);
    }
  }

  unregisterDataChangeListener(listener: DataChangeListener): void {
    const index: number = this.listeners.indexOf(listener);
    if (index >= 0) {
      this.listeners.splice(index, 1);
    }
  }

  setData(items: T[]): void {
    this.data = items;
    for (let index = 0; index < this.listeners.length; index++) {
      this.listeners[index].onDataReloaded();
    }
  }

  append(items: T[]): void {
    if (items.length === 0) {
      return;
    }
    const start: number = this.data.length;
    this.data = this.data.concat(items);
    for (let index = 0; index < items.length; index++) {
      for (let listenerIndex = 0; listenerIndex < this.listeners.length; listenerIndex++) {
        this.listeners[listenerIndex].onDataAdd(start + index);
      }
    }
  }

  update(index: number, item: T): void {
    if (index < 0 || index >= this.data.length) {
      return;
    }
    this.data[index] = item;
    for (let listenerIndex = 0; listenerIndex < this.listeners.length; listenerIndex++) {
      this.listeners[listenerIndex].onDataChange(index);
    }
  }

  removeAt(index: number): void {
    if (index < 0 || index >= this.data.length) {
      return;
    }
    this.data.splice(index, 1);
    for (let listenerIndex = 0; listenerIndex < this.listeners.length; listenerIndex++) {
      this.listeners[listenerIndex].onDataDelete(index);
    }
  }

  snapshot(): T[] {
    return this.data;
  }
}
