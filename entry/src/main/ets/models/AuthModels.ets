export interface WaveUser {
  id: number;
  username: string;
  display_name?: string | null;
  email?: string | null;
  avatar_url?: string | null;
  created_at?: string | null;
}

export interface LoginData {
  access_token: string;
  user: WaveUser;
}

export interface LoginEnvelope {
  ok: boolean;
  data?: LoginData;
  error?: string;
  detail?: string;
  retry_after_seconds?: number;
}

export interface UserEnvelope {
  ok: boolean;
  data?: WaveUser;
  error?: string;
  detail?: string;
}
