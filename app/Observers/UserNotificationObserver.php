<?php

namespace App\Observers;

use App\Events\UserNotificationsChanged;
use App\Models\User;
use Illuminate\Notifications\DatabaseNotification;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Log;

class UserNotificationObserver
{
    public function saved(DatabaseNotification $notification): void
    {
        if ($notification->notifiable_type !== User::class || ! is_numeric($notification->notifiable_id)) {
            return;
        }

        $userId = (int) $notification->notifiable_id;

        DB::afterCommit(function () use ($userId): void {
            try {
                UserNotificationsChanged::dispatch($userId);
            } catch (\Throwable $exception) {
                Log::warning('A notification was saved but its live update could not be broadcast.', [
                    'user_id' => $userId,
                    'exception' => $exception,
                ]);
            }
        });
    }
}
