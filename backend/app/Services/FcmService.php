<?php

namespace App\Services;

use App\Models\DeviceToken;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;

/**
 * خدمة إرسال إشعارات Firebase Cloud Messaging (HTTP v1 API)
 * مكتوبة بـ PHP نقي بدون باكدجات خارجية تماشيًا مع معمارية بصائر.
 */
class FcmService
{
    private function loadCredentials(): ?array
    {
        $path = env('FIREBASE_CREDENTIALS', storage_path('app/firebase-service-account.json'));
        if (! $path || ! is_file($path)) {
            return null;
        }

        $json = json_decode((string) file_get_contents($path), true);
        if (! is_array($json) || empty($json['project_id']) || empty($json['client_email']) || empty($json['private_key'])) {
            return null;
        }

        return $json;
    }

    private function base64UrlEncode(string $data): string
    {
        return rtrim(strtr(base64_encode($data), '+/', '-_'), '=');
    }

    private function getAccessToken(array $creds): ?string
    {
        $cacheKey = 'fcm_v1_access_token_' . md5((string) $creds['client_email']);

        return Cache::remember($cacheKey, 3000, function () use ($creds) {
            $now = time();
            $header = $this->base64UrlEncode(json_encode(['alg' => 'RS256', 'typ' => 'JWT']));
            $claim = $this->base64UrlEncode(json_encode([
                'iss' => $creds['client_email'],
                'scope' => 'https://www.googleapis.com/auth/firebase.messaging',
                'aud' => 'https://oauth2.googleapis.com/token',
                'iat' => $now,
                'exp' => $now + 3600,
            ]));

            $signature = '';
            $ok = @openssl_sign("$header.$claim", $signature, $creds['private_key'], OPENSSL_ALGO_SHA256);
            if (! $ok) {
                Log::warning('FCM: openssl_sign failed');
                return null;
            }

            $jwt = "$header.$claim." . $this->base64UrlEncode($signature);

            $res = Http::asForm()->timeout(10)->post('https://oauth2.googleapis.com/token', [
                'grant_type' => 'urn:ietf:params:oauth:grant-type:jwt-bearer',
                'assertion' => $jwt,
            ]);

            if (! $res->successful()) {
                Log::warning('FCM: OAuth token exchange failed', ['status' => $res->status()]);
                return null;
            }

            return $res->json('access_token');
        });
    }

    public function sendToToken(string $token, string $title, string $body, array $data = []): bool
    {
        $creds = $this->loadCredentials();
        if (! $creds) {
            return false;
        }

        $accessToken = $this->getAccessToken($creds);
        if (! $accessToken) {
            return false;
        }

        $stringData = [];
        foreach ($data as $k => $v) {
            $stringData[(string) $k] = (string) $v;
        }

        $url = "https://fcm.googleapis.com/v1/projects/{$creds['project_id']}/messages:send";

        try {
            $res = Http::withToken($accessToken)->timeout(10)->post($url, [
                'message' => [
                    'token' => $token,
                    'notification' => [
                        'title' => $title,
                        'body' => $body,
                    ],
                    'data' => $stringData,
                    'android' => [
                        'priority' => 'high',
                        'notification' => [
                            'channel_id' => 'basaer_general',
                            'sound' => 'default',
                        ],
                    ],
                    'apns' => [
                        'payload' => [
                            'aps' => [
                                'sound' => 'default',
                            ],
                        ],
                    ],
                ],
            ]);

            if ($res->successful()) {
                return true;
            }

            $errCode = (string) $res->json('error.details.0.errorCode', $res->json('error.status', ''));
            if (in_array($errCode, ['UNREGISTERED', 'INVALID_ARGUMENT'], true)) {
                DeviceToken::where('token', $token)->delete();
            }

            Log::info('FCM send failed', ['status' => $res->status(), 'error' => $errCode]);
        } catch (\Throwable $e) {
            Log::warning('FCM exception: ' . $e->getMessage());
        }

        return false;
    }

    public function sendToReader(int $readerId, string $title, string $body, array $data = []): int
    {
        $tokens = DeviceToken::where('reader_id', $readerId)->pluck('token');
        $sent = 0;

        foreach ($tokens as $token) {
            if ($this->sendToToken($token, $title, $body, $data)) {
                $sent++;
            }
        }

        return $sent;
    }

    public function sendToTopic(string $topic, string $title, string $body, array $data = []): bool
    {
        $creds = $this->loadCredentials();
        if (! $creds) {
            return false;
        }

        $accessToken = $this->getAccessToken($creds);
        if (! $accessToken) {
            return false;
        }

        $stringData = [];
        foreach ($data as $k => $v) {
            $stringData[(string) $k] = (string) $v;
        }

        $url = "https://fcm.googleapis.com/v1/projects/{$creds['project_id']}/messages:send";

        try {
            $res = Http::withToken($accessToken)->timeout(10)->post($url, [
                'message' => [
                    'topic' => $topic,
                    'notification' => [
                        'title' => $title,
                        'body' => $body,
                    ],
                    'data' => $stringData,
                ],
            ]);

            return $res->successful();
        } catch (\Throwable $e) {
            Log::warning('FCM topic exception: ' . $e->getMessage());
            return false;
        }
    }
}
