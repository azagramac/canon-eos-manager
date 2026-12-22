#ifndef CAMERA_BRIDGE_H
#define CAMERA_BRIDGE_H

#include <stdint.h>
#include <stddef.h>

#if defined(_WIN32) || defined(__CYGWIN__)
  #define CB_API __declspec(dllexport)
#else
  #define CB_API __attribute__((visibility("default")))
#endif

#ifdef __cplusplus
extern "C" {
#endif

/* Status and error codes (aligned with libgphoto2 where applicable) */
#define CB_OK                          0
#define CB_ERR_GENERIC                -1
#define CB_ERR_INVALID_ARG            -2
#define CB_ERR_NOT_CONNECTED          -3
#define CB_ERR_ALREADY_CONNECTED      -4
#define CB_ERR_READ_ONLY              -5
#define CB_ERR_WIDGET_NOT_FOUND       -6
#define CB_ERR_OUT_OF_MEMORY          -7
#define CB_ERR_IO_USB_CLAIM           -53  /* GP_ERROR_IO_USB_CLAIM */
#define CB_ERR_CAMERA_BUSY            -110 /* GP_ERROR_CAMERA_BUSY */
#define CB_ERR_MODEL_NOT_FOUND        -105 /* GP_ERROR_MODEL_NOT_FOUND */

/* Clock synchronization modes for Canon EOS cameras */
#define CB_TIME_MODE_LOCAL             0   /* Writes raw UNIX epoch directly to /main/settings/datetime */
#define CB_TIME_MODE_UTC               1   /* Uses UTC (/main/actions/syncdatetime) */

typedef struct CbByteBuffer {
    uint8_t* data;
    size_t size;
} CbByteBuffer;

/* Lifecycle */
CB_API const char* cb_version(void);
CB_API int32_t cb_init(void);
CB_API void cb_shutdown(void);

/* Error reporting */
CB_API int32_t cb_get_last_error_code(void);
CB_API char* cb_get_last_error_message(void);
CB_API char* cb_get_last_error_json(void);

/* Free memory allocated by the bridge */
CB_API void cb_free_string(char* ptr);
CB_API void cb_free_bytes(CbByteBuffer buf);

/* USB/PTP detection and connection */
CB_API char* cb_list_cameras_json(void);
CB_API int32_t cb_connect(const char* port);
CB_API int32_t cb_disconnect(void);
CB_API int32_t cb_is_connected(void);

/* Summary, storage, and full configuration tree */
CB_API char* cb_get_summary_json(void);
CB_API char* cb_get_config_tree_json(void);
CB_API char* cb_get_config_value_json(const char* path);
CB_API int32_t cb_set_config_string(const char* path, const char* value);
CB_API int32_t cb_set_config_int(const char* path, int64_t value);

/* Clock sync and host NTP status */
CB_API char* cb_get_ntp_status_json(void);
CB_API int32_t cb_sync_datetime(int32_t mode, int64_t epoch_seconds);

/* Remote control: Live View and capture */
CB_API int32_t cb_capture_preview(CbByteBuffer* out_jpeg);
CB_API char* cb_capture_image_json(const char* save_dir, int32_t keep_on_camera);
CB_API char* cb_capture_only_json(void);
CB_API char* cb_download_file_json(const char* folder, const char* name, const char* save_dir, int32_t keep_on_camera);
CB_API int32_t cb_trigger_autofocus(void);
CB_API int32_t cb_drive_manual_focus(const char* step_label);

/* gphoto2 library metadata */
CB_API char* cb_get_gphoto2_info_json(void);

#ifdef __cplusplus
}
#endif

#endif /* CAMERA_BRIDGE_H */
