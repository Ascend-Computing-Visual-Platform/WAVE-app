import { WaveUser } from '../models/AuthModels';

export class AppSession {
  private static readonly singleton: AppSession = new AppSession();
  private accessToken: string = '';
  private currentUser: WaveUser | null = null;

  static shared(): AppSession {
    return AppSession.singleton;
  }

  setAuthenticated(token: string, user: WaveUser): void {
    this.accessToken = token;
    this.currentUser = user;
  }

  clear(): void {
    this.accessToken = '';
    this.currentUser = null;
  }

  token(): string {
    return this.accessToken;
  }

  user(): WaveUser | null {
    return this.currentUser;
  }

  isAuthenticated(): boolean {
    return this.accessToken.length > 0 && this.currentUser !== null;
  }
}
