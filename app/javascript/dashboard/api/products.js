/* global axios */
import ApiClient from './ApiClient';

class ProductsAPI extends ApiClient {
  constructor() {
    super('products', { accountScoped: true });
  }

  get() {
    return axios.get(this.url);
  }

  create(data) {
    return axios.post(this.url, { product: data });
  }

  update(id, data) {
    return axios.patch(`${this.url}/${id}`, { product: data });
  }

  delete(id) {
    return axios.delete(`${this.url}/${id}`);
  }
}

export default new ProductsAPI();
