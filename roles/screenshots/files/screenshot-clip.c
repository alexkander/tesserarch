/*
 * screenshot-clip FILE.png
 *
 * Puts a screenshot on the Wayland clipboard as both the image and its path,
 * so each application takes the form it understands: an image editor, a
 * browser or a chat gets the picture, and a terminal gets the absolute path.
 *
 * wl-copy cannot do this. It offers a single MIME type per copy, and a
 * clipboard selection is one offer: a second wl-copy replaces the first rather
 * than adding to it. This program makes the one offer with every type.
 *
 * It uses ext-data-control-v1, which lets a client own the selection without
 * a window or keyboard focus, and stays in the background serving pastes
 * until something else is copied.
 */
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <limits.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>
#include <wayland-client.h>

#include "ext-data-control-v1-client-protocol.h"

static struct wl_seat *seat;
static struct ext_data_control_manager_v1 *manager;
static const char *image_path;
static char path_text[PATH_MAX];
static char *uri_list;
static int running = 1;

static const char *const text_types[] = {
	"text/plain;charset=utf-8", "text/plain", "UTF8_STRING", "STRING", "TEXT",
};

static void write_all(int fd, const char *data, size_t len)
{
	while (len > 0) {
		ssize_t n = write(fd, data, len);
		if (n < 0) {
			if (errno == EINTR)
				continue;
			return; /* The reader went away; nothing to recover. */
		}
		data += n;
		len -= (size_t)n;
	}
}

static void send_file(int fd, const char *path)
{
	char buf[65536];
	ssize_t n;
	int in = open(path, O_RDONLY | O_CLOEXEC);

	if (in < 0)
		return;
	while ((n = read(in, buf, sizeof buf)) > 0)
		write_all(fd, buf, (size_t)n);
	close(in);
}

static void source_send(void *data, struct ext_data_control_source_v1 *source,
			const char *mime_type, int32_t fd)
{
	(void)data;
	(void)source;
	if (strcmp(mime_type, "image/png") == 0)
		send_file(fd, image_path);
	else if (strcmp(mime_type, "text/uri-list") == 0)
		write_all(fd, uri_list, strlen(uri_list));
	else
		write_all(fd, path_text, strlen(path_text));
	close(fd);
}

static void source_cancelled(void *data, struct ext_data_control_source_v1 *source)
{
	/* Something else was copied: this offer is over. */
	(void)data;
	(void)source;
	running = 0;
}

static const struct ext_data_control_source_v1_listener source_listener = {
	.send = source_send,
	.cancelled = source_cancelled,
};

static void registry_global(void *data, struct wl_registry *registry, uint32_t name,
			    const char *interface, uint32_t version)
{
	(void)data;
	(void)version;
	if (strcmp(interface, wl_seat_interface.name) == 0 && !seat)
		seat = wl_registry_bind(registry, name, &wl_seat_interface, 1);
	else if (strcmp(interface, ext_data_control_manager_v1_interface.name) == 0)
		manager = wl_registry_bind(registry, name, &ext_data_control_manager_v1_interface, 1);
}

static void registry_global_remove(void *data, struct wl_registry *registry, uint32_t name)
{
	(void)data;
	(void)registry;
	(void)name;
}

static const struct wl_registry_listener registry_listener = {
	.global = registry_global,
	.global_remove = registry_global_remove,
};

/* file:// URI with every byte outside the unreserved set percent-encoded. */
static char *file_uri(const char *path)
{
	static const char hex[] = "0123456789ABCDEF";
	char *uri = malloc(strlen("file://") + 3 * strlen(path) + strlen("\r\n") + 1);
	char *p;

	if (!uri)
		return NULL;
	p = stpcpy(uri, "file://");
	for (const unsigned char *s = (const unsigned char *)path; *s; s++) {
		if ((*s >= 'A' && *s <= 'Z') || (*s >= 'a' && *s <= 'z') ||
		    (*s >= '0' && *s <= '9') || strchr("/-._~", *s)) {
			*p++ = (char)*s;
		} else {
			*p++ = '%';
			*p++ = hex[*s >> 4];
			*p++ = hex[*s & 15];
		}
	}
	strcpy(p, "\r\n");
	return uri;
}

int main(int argc, char **argv)
{
	struct wl_display *display;
	struct ext_data_control_device_v1 *device;
	struct ext_data_control_source_v1 *source;

	if (argc != 2) {
		fprintf(stderr, "usage: %s FILE.png\n", argv[0]);
		return 2;
	}
	if (!realpath(argv[1], path_text)) {
		perror(argv[1]);
		return 1;
	}
	image_path = path_text;
	uri_list = file_uri(path_text);
	if (!uri_list)
		return 1;

	display = wl_display_connect(NULL);
	if (!display) {
		fprintf(stderr, "screenshot-clip: no Wayland display\n");
		return 1;
	}
	wl_registry_add_listener(wl_display_get_registry(display), &registry_listener, NULL);
	wl_display_roundtrip(display);
	if (!seat || !manager) {
		fprintf(stderr, "screenshot-clip: compositor lacks ext-data-control-v1\n");
		return 1;
	}

	source = ext_data_control_manager_v1_create_data_source(manager);
	ext_data_control_source_v1_add_listener(source, &source_listener, NULL);
	ext_data_control_source_v1_offer(source, "image/png");
	ext_data_control_source_v1_offer(source, "text/uri-list");
	for (size_t i = 0; i < sizeof text_types / sizeof *text_types; i++)
		ext_data_control_source_v1_offer(source, text_types[i]);

	device = ext_data_control_manager_v1_get_data_device(manager, seat);
	ext_data_control_device_v1_set_selection(device, source);
	wl_display_roundtrip(display);

	/*
	 * Serve pastes from the background, so the caller returns at once. A
	 * reader closing its end early must not kill the process mid-offer.
	 */
	signal(SIGPIPE, SIG_IGN);
	if (fork() > 0)
		return 0;
	setsid();

	while (running && wl_display_dispatch(display) != -1)
		;
	return 0;
}
