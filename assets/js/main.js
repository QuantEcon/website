(function() {
  "use strict";

  /**
   * Sponsor announcement bar — show unless previously dismissed
   */
  const sponsorBar = document.getElementById('sponsor-bar');
  // sessionStorage throws where site data is blocked, and an uncaught error here would stop
  // everything below; there, a dismissed bar comes back on the next page
  let sponsorBarDismissed = false;
  try { sponsorBarDismissed = !!sessionStorage.getItem('sponsor-bar-dismissed'); } catch (e) {}
  if (sponsorBar && !sponsorBarDismissed) {
    sponsorBar.style.display = '';
    document.body.classList.add('sponsor-bar-visible');
    // Set CSS variable for actual bar height
    const barHeight = sponsorBar.offsetHeight;
    document.documentElement.style.setProperty('--sponsor-bar-height', barHeight + 'px');

    const closeBtn = sponsorBar.querySelector('.sponsor-bar-close');
    if (closeBtn) {
      closeBtn.addEventListener('click', function() {
        sponsorBar.style.display = 'none';
        document.body.classList.remove('sponsor-bar-visible');
        document.documentElement.style.removeProperty('--sponsor-bar-height');
        try { sessionStorage.setItem('sponsor-bar-dismissed', '1'); } catch (e) {}
      });
    }
  }

  const select = (el, all = false) => {
    el = el.trim()
    if (all) {
      return [...document.querySelectorAll(el)]
    } else {
      return document.querySelector(el)
    }
  }

  /**
   * Toggle .header-scrolled class to #header when page is scrolled
   */
  let selectHeader = select('#header')
  if (selectHeader) {
    const headerScrolled = () => {
      if (window.scrollY > 100) {
        selectHeader.classList.add('header-scrolled')
      } else {
        selectHeader.classList.remove('header-scrolled')
      }
    }
    window.addEventListener('load', headerScrolled)
    document.addEventListener('scroll', headerScrolled)
  }

  /**
   * Back to top button
   */
  let backtotop = select('.back-to-top')
  if (backtotop) {
    const toggleBacktotop = () => {
      if (window.scrollY > 100) {
        backtotop.classList.add('active')
      } else {
        backtotop.classList.remove('active')
      }
    }
    window.addEventListener('load', toggleBacktotop)
    document.addEventListener('scroll', toggleBacktotop)
  }

  /**
   * Navigation: the mobile menu button and the dropdown buttons
   */
  const navbar = select('#navbar')
  const navToggle = select('.mobile-nav-toggle')
  const dropdownToggles = select('.navbar .dropdown > .dropdown-toggle', true)
  const isMobileNav = () => !!navbar && navbar.classList.contains('navbar-mobile')
  const setExpanded = (toggle, open) => toggle.setAttribute('aria-expanded', open ? 'true' : 'false')

  // The mobile menu lists every submenu open; on wider screens they start closed
  const setMobileNav = (open) => {
    navbar.classList.toggle('navbar-mobile', open)
    const icon = navToggle.querySelector('i')
    if (icon) {
      icon.classList.toggle('bi-list', !open)
      icon.classList.toggle('bi-x', open)
    }
    setExpanded(navToggle, open)
    navToggle.setAttribute('aria-label', open ? 'Close menu' : 'Open menu')
    dropdownToggles.forEach(toggle => setExpanded(toggle, open))
  }

  if (navbar && navToggle) {
    navToggle.addEventListener('click', () => setMobileNav(!isMobileNav()))
    document.addEventListener('keydown', (e) => {
      if (e.key === 'Escape' && isMobileNav()) {
        setMobileNav(false)
        navToggle.focus()
      }
    })
  }

  // Each dropdown button opens and closes its menu at every width; aria-expanded
  // carries the state, and the CSS shows a desktop menu while it is "true"
  dropdownToggles.forEach((toggle, i) => {
    const item = toggle.parentElement
    const menu = toggle.nextElementSibling
    setExpanded(toggle, false)
    toggle.querySelectorAll('i').forEach(icon => icon.setAttribute('aria-hidden', 'true'))
    if (menu) {
      if (!menu.id) menu.id = 'nav-submenu-' + (i + 1)
      toggle.setAttribute('aria-controls', menu.id)
    }
    toggle.addEventListener('click', (e) => {
      e.preventDefault()
      const open = toggle.getAttribute('aria-expanded') !== 'true'
      if (open && !isMobileNav()) {
        dropdownToggles.forEach(other => { if (other !== toggle) setExpanded(other, false) })
      }
      setExpanded(toggle, open)
    })
    item.addEventListener('keydown', (e) => {
      if (e.key === 'Escape' && !isMobileNav() && toggle.getAttribute('aria-expanded') === 'true') {
        e.stopPropagation()
        setExpanded(toggle, false)
        toggle.focus()
      }
    })
    item.addEventListener('focusout', (e) => {
      if (!isMobileNav() && !item.contains(e.relatedTarget)) setExpanded(toggle, false)
    })
  })

  // A click elsewhere closes an open desktop menu
  document.addEventListener('click', (e) => {
    if (isMobileNav()) return
    dropdownToggles.forEach(toggle => {
      if (!toggle.parentElement.contains(e.target)) setExpanded(toggle, false)
    })
  })

  /**
   * Skip link: move keyboard focus to the main content, not just the scroll position
   */
  const skipLink = select('.skip-link')
  if (skipLink) {
    skipLink.addEventListener('click', () => {
      const main = select('#main')
      if (main) {
        main.setAttribute('tabindex', '-1')
        main.focus()
      }
    })
  }

  /**
   * News cards collapse with Bootstrap's script; if it didn't load, show them open
   */
  if (!(window.bootstrap && window.bootstrap.Collapse)) {
    select('.news-card .collapse', true).forEach(el => el.classList.add('show'))
  }

  /**
   * Smooth scroll for anchor links
   */
  select('a[href^="#"]:not(.skip-link)', true).forEach(el => {
    el.addEventListener('click', function(e) {
      if (!this.hash || this.hash === '#') return
      const target = select(this.hash)
      if (target) {
        e.preventDefault()
        let header = select('#header')
        let offset = header ? header.offsetHeight : 0
        window.scrollTo({
          top: target.offsetTop - offset,
          behavior: 'smooth'
        })
      }
    })
  })

})()
