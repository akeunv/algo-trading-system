using Windows.UI.Notifications.Management;

namespace NotificationService;

/// <summary>Where the toasts come from. ToastReader reads them from Windows, and the tests put a
/// fake in its place.</summary>
public interface IToastSource
{
    UserNotificationListenerAccessStatus AccessStatus { get; }

    Task<Toast?> ReadLatestAsync();
}
