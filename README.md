# Disable-update-only-AMD-GPU
How to exclude AMD graphics card updates from the update list while allowing other devices to continue updating normally:

Open Device Manager (press Win + X > select Device Manager).

Expand the "Display adapters" section, right-click on your graphics card, and select "Properties."

Go to the "Details" tab and select "Hardware Ids" from the "Property" dropdown menu. Right-click and copy the first ID string.

Open the Group Policy Editor (press Win + R > type "gpedit.msc" > press Enter) and navigate to: Computer Configuration > Administrative Templates > System > Device Installation > Device Installation Restrictions.

Double-click on the policy: "Prevent installation of devices that match any of these device IDs."

Select "Enabled," click the "Show..." button, paste the Hardware ID you copied earlier, then click "OK" and "Apply."

NOTE: When you want to install a new driver, disable this policy first to perform the installation, then re-enable it afterward.
