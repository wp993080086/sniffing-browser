// 设计稿嵌入模式：preview.html 总览用 iframe 带 ?embed=1 加载时，
// 去掉页面外框（body 留白 + page-title），只露手机壳，保证 844 高完整。
// 配套样式在 base.css 的 html.embed 规则。
(function () {
  if (location.search.indexOf('embed=1') >= 0) {
    document.documentElement.classList.add('embed');
  }
})();
