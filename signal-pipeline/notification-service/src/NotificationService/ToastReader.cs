using Windows.UI.Notifications;
using Windows.UI.Notifications.Management;

namespace NotificationService;

public sealed class ToastReader : IToastSource
{
    private readonly UserNotificationListener listener = UserNotificationListener.Current;

    public UserNotificationListenerAccessStatus AccessStatus => listener.GetAccessStatus();

    public async Task<Toast?> ReadLatestAsync()
    {
        IReadOnlyList<UserNotification> notifications = await listener.GetNotificationsAsync(NotificationKinds.Toast);

        if (notifications.Count == 0)
        {
            return null;
        }

        UserNotification latest = notifications[^1];

        NotificationBinding? binding = latest.Notification.Visual.GetBinding(KnownNotificationBindings.ToastGeneric);

        string[] lines = binding?.GetTextElements().Select(element => element.Text).ToArray() ?? [];

        return new Toast(latest.Id, latest.AppInfo.PackageFamilyName, latest.CreationTime, lines);
    }
}
