export default {
  fetch(request) {
    const url = new URL(request.url);
    url.protocol = "https:";
    url.hostname = "vanillak.games";
    url.port = "";
    return Response.redirect(url.href, 301);
  },
};
