import QtQuick

// Compose public UI contributions only. Dependencies are required QML properties,
// wired by the caller; services never look one another up by string.
QtObject {
    id: root
    default property list<Layer> layers
    readonly property var catalog: compose()
    readonly property var widgets: catalog.widgets
    readonly property var actions: catalog.actions
    readonly property string error: catalog.error

    function compose() {
        const widgets = Object.create(null);
        const routes = Object.create(null);
        const actions = [];
        const keys = new Set();
        function reserve(key) {
            if (typeof key !== "string" || !/^[a-z][a-z0-9-]*$/.test(key)) throw Error("Invalid layer key: " + key);
            if (keys.has(key)) throw Error("Duplicate layer key: " + key);
            keys.add(key);
        }
        try {
            for (const layer of layers) {
                reserve(layer.key);
                if (layer.widget) widgets[layer.key] = layer.widget;
                if (layer.sheet) routes[layer.key] = {layer};
                for (const alias of Object.keys(layer.sections)) {
                    reserve(alias);
                    const section = layer.sections[alias];
                    if (!layer.sheet || typeof section !== "string" || !section)
                        throw Error("Invalid sheet section: " + alias);
                    routes[alias] = {layer, section};
                }
                for (const action of layer.actions) {
                    const id = action.id ?? layer.key;
                    if (routes[id]?.layer !== layer || typeof action.name !== "string" || !action.name.trim())
                        throw Error("Invalid launcher action for " + layer.key + ": " + id);
                    if (actions.some(a => a.id === id)) throw Error("Duplicate launcher action: " + id);
                    actions.push({id, name: action.name, icon: action.icon,
                        description: action.description, keywords: action.keywords});
                }
            }
            return {widgets, routes, actions, error: ""};
        } catch (e) {
            return {widgets: Object.create(null), routes: Object.create(null), actions: [], error: String(e)};
        }
    }

    function dispatch(key, toggle) {
        const route = catalog.routes[key];
        if (!route) return false;
        if (toggle && !route.section) route.layer.sheet.toggle();
        else route.layer.sheet.open(route.section);
        return true;
    }
    function shortcut(key) {
        const route = catalog.routes[key];
        return !!route && dispatch(key, route.layer.toggleFromShortcut);
    }
    function status() {
        return JSON.stringify({error, layers: layers.map(l => l.key),
            widgets: Object.keys(widgets), routes: Object.keys(catalog.routes),
            actions: actions.map(a => a.id),
            active: layers.find(l => l.sheet && l.sheet.opened)?.key || ""});
    }
    onErrorChanged: if (error) console.error("Layer composition:", error)
}
